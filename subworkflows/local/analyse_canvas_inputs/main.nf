// TODO nf-core: If in doubt look at other nf-core/subworkflows to see how we are doing things! :)
//               https://github.com/nf-core/modules/tree/master/subworkflows
//               You can also ask for help via your pull request or on the #subworkflows channel on the nf-core Slack workspace:
//               https://nf-co.re/join
// TODO nf-core: A subworkflow SHOULD import at least two modules
include { GENOMESIZECREATE   } from '../../../modules/local/genomesizecreate/main'
include { GENOMESIZEANNOTATE } from '../../../modules/local/genomesizeannotate/main'
include { GENOMESIZECOMPARE  } from '../../../modules/local/genomesizecompare/main'

include { KMERCREATE         } from '../../../modules/local/kmercreate/main'
include { KMERCOMPARE        } from '../../../modules/local/kmercompare/main'
include { KMERINSPECT        } from '../../../modules/local/kmerinspect/main'
include { KMERCHECK          } from '../../../modules/local/kmercheck/main'

workflow ANALYSE_CANVAS_INPUTS {

    take:
    // TODO nf-core: edit input (take) channels
    ch_references      // [ val(meta), path(fasta), path(fai), path(dict) ]
    ch_original_inputs // [ val(meta), path(xml), path(kmer), path(filter) ]
    ch_auxiliary       // Assembly-specific auxiliary files

    main:
    // TODO nf-core: substitute modules here for the modules of your subworkflow

    def ch_versions = channel.empty()
    def ch_multiqc_files = channel.empty()

    //
    // GenomeSize.xml analysis
    //
    def ch_original_xml = ch_original_inputs
        .map { meta, xml, _kmer, _filter ->
            [meta, xml]
        }
        .first()

    GENOMESIZECREATE (
        ch_references.map { meta, fasta, _fai, _dict ->
            [meta, fasta]
        }
    )

    ch_versions = ch_versions.mix(GENOMESIZECREATE.out.versions)

    GENOMESIZEANNOTATE (
        GENOMESIZECREATE.out.xml,
        ch_original_xml
    )

    ch_versions = ch_versions.mix(GENOMESIZEANNOTATE.out.versions)

    GENOMESIZECOMPARE (
        ch_original_xml,
        GENOMESIZEANNOTATE.out.xml
    )

    ch_versions = ch_versions.mix(GENOMESIZECOMPARE.out.versions)

    ch_multiqc_files = ch_multiqc_files.mix(
        GENOMESIZECOMPARE.out.comparison.map { _meta, _meta2, report ->
            report
        }
    )

    //
    // K-mer reference analysis
    //

    // Obtain the original Canvas k-mer mask.
    def ch_original_kmer = ch_original_inputs
        .map { meta, _xml, kmer, _filter ->
            [meta, kmer]
        }
        .first()

    // Separate references with precomputed masks from those requiring generation.
    def ch_kmer_inputs = ch_references
        .branch { meta, _fasta, _fai, _dict ->
            existing: meta.kmer_1_40
            generate: true
        }

    KMERCREATE (
        ch_kmer_inputs.generate
            .map { meta, fasta, _fai, _dict ->
                [meta, fasta, 'modern']
            }
    )

    ch_versions = ch_versions.mix(KMERCREATE.out.versions)

    def ch_kmer_existing = ch_kmer_inputs.existing
        .map { meta, _fasta, _fai, _dict ->
            [meta, 'modern', file(meta.kmer_1_40, checkIfExists: true)]
        }

    // Combine precomputed and newly generated masks.
    def ch_kmer_generated = ch_kmer_existing
        .mix(KMERCREATE.out.kmer)

    // Compare each mask against the original Canvas mask.
    KMERCOMPARE (
        ch_original_kmer,
        ch_kmer_generated
    )

    ch_versions = ch_versions.mix(KMERCOMPARE.out.versions)

    ch_multiqc_files = ch_multiqc_files.mix(
        KMERCOMPARE.out.comparison.map { _meta, _meta2, _mode, report ->
            report
        }
    )

    // Associate each differences report with its corresponding generated mask.
    // Include the generation mode to distinguish masks from different Canvas versions.
    def ch_kmer_differences = KMERCOMPARE.out.differences
        .map { meta, meta2, mode, differences ->
            [[meta2.id, mode], meta, meta2, mode, differences]
        }
        .join(
            ch_kmer_generated.map { meta, mode, kmer ->
                [[meta.id, mode], kmer]
            },
            failOnDuplicate: true,
            failOnMismatch: true
        )
        .map { _key, meta, meta2, mode, differences, kmer ->
            [meta, meta2, mode, differences, kmer]
        }

    // Inspect nucleotide and case differences in both masks.
    def ch_kmerinspect_inputs = ch_kmer_differences
        .map { meta, meta2, mode, differences, generated_kmer ->
            [meta.id, meta, meta2, mode, differences, generated_kmer]
        }
        .combine(
            ch_original_inputs.map { meta, _xml, kmer, _filter ->
                [meta.id, kmer]
            },
            by: 0
        )
        .map { _id, meta, meta2, mode, differences, generated_kmer, original_kmer ->
            [meta, meta2, mode, original_kmer, generated_kmer, differences]
        }

    KMERINSPECT (
        ch_kmerinspect_inputs
    )

    ch_versions = ch_versions.mix(KMERINSPECT.out.versions)

    // Associate each differences report with the underlying reference genome.
    def ch_kmercheck_inputs = KMERCOMPARE.out.differences
        .map { meta, meta2, mode, differences ->
            [meta2.id, meta, meta2, mode, differences]
        }
        .combine(
            ch_references.map { meta, fasta, _fai, _dict ->
                [meta.id, fasta]
            },
            by: 0
        )
        .map { _id, meta, meta2, mode, differences, fasta ->
            [meta, meta2, mode, fasta, differences]
        }

    // Investigate uniqueness disagreements by counting exact k-mer occurrences.
    KMERCHECK (
        ch_kmercheck_inputs
    )

    ch_versions = ch_versions.mix(KMERCHECK.out.versions)

    //
    // Filter BED analysis
    //

    //
    // Ploidy file analysis
    //

    emit:
    // TODO nf-core: edit emitted channels
    genomesize_generated   = GENOMESIZECREATE.out.xml
    genomesize_annotated   = GENOMESIZEANNOTATE.out.xml
    genomesize_comparison  = GENOMESIZECOMPARE.out.comparison
    genomesize_differences = GENOMESIZECOMPARE.out.differences

    kmer_generated         = ch_kmer_generated
    kmer_generation_log    = KMERCREATE.out.log
    kmer_comparison        = KMERCOMPARE.out.comparison
    kmer_contigs           = KMERCOMPARE.out.contigs
    kmer_differences       = KMERCOMPARE.out.differences
    kmer_unmatched_contigs = KMERCOMPARE.out.unmatched_contigs
    kmer_inspection        = KMERINSPECT.out.inspection
    kmer_check_report      = KMERCHECK.out.report
    kmer_check_results     = KMERCHECK.out.results

    multiqc_files = ch_multiqc_files
    versions      = ch_versions
}
