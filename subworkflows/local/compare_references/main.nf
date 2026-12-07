// TODO nf-core: If in doubt look at other nf-core/subworkflows to see how we are doing things! :)
//               https://github.com/nf-core/modules/tree/master/subworkflows
//               You can also ask for help via your pull request or on the #subworkflows channel on the nf-core Slack workspace:
//               https://nf-co.re/join
// TODO nf-core: A subworkflow SHOULD import at least two modules

include { COMPAREFAI } from '../../../modules/local/comparefai/main'
include { COMPAREDICT } from '../../../modules/local/comparedict/main'
include { COMPARECHR } from '../../../modules/local/comparechr/main'

workflow COMPARE_REFERENCES {

    take:
    // TODO nf-core: edit input (take) channels
    ch_references // channel: [ val(meta), path(fasta), path(fai), path(dict) ]

    main:
    // TODO nf-core: substitute modules here for the modules of your subworkflow

    def ch_versions = channel.empty()
    def ch_multiqc_files = channel.empty()

    //
    // Separate original and candidate references
    //
    def ch_original = ch_references
        .filter { meta, _fasta, _fai, _dict -> meta.role == 'original' }
        .first()

    def ch_candidates = ch_references
        .filter { meta, _fasta, _fai, _dict -> meta.role == 'candidate' }

    //
    // Compare FASTA indexes
    //
    COMPAREFAI (
        ch_original.map { meta, _fasta, fai, _dict -> [meta, fai] },
        ch_candidates.map { meta, _fasta, fai, _dict -> [meta, fai] }
    )

    ch_versions = ch_versions.mix(COMPAREFAI.out.versions)

    ch_multiqc_files = ch_multiqc_files.mix(
        COMPAREFAI.out.comparison.map { _meta, _meta2, report -> report }
    )

    //
    // Compare sequence dictionaries
    //
    COMPAREDICT (
        ch_original.map { meta, _fasta, _fai, dict -> [meta, dict] },
        ch_candidates.map { meta, _fasta, _fai, dict -> [meta, dict] }
    )

    ch_versions = ch_versions.mix(COMPAREDICT.out.versions)
    ch_multiqc_files = ch_multiqc_files.mix(
        COMPAREDICT.out.comparison.map { _meta, _meta2, report -> report }
    )

    //
    // Select shared contigs with mismatching MD5 checksums
    //
    def ch_md5_mismatches = COMPAREDICT.out.differences
        .flatMap { meta, meta2, differences ->
            differences.readLines()
                .drop(1)
                .collect { it -> it.split('\t') }
                .findAll { it -> it[5] == 'MD5_MISMATCH' }
                .collect { fields ->
                    [meta.id, meta2.id, fields[0]]
                }
        }

    //
    // Associate mismatches with the original reference
    //
    def ch_original_files = ch_original
        .map { meta, fasta, fai, _dict ->
            [meta.id, meta, fasta, fai]
        }

    def ch_candidate_files = ch_candidates
        .map { meta, fasta, fai, _dict ->
            [meta.id, meta, fasta, fai]
        }

    def ch_comparechr_input = ch_md5_mismatches
        .combine(ch_original_files, by: 0)
        .map { _original_id, candidate_id, contig, meta, fasta, fai ->
            [candidate_id, contig, meta, fasta, fai]
        }
        .combine(ch_candidate_files, by: 0)
        .map { _candidate_id, contig, meta, fasta, fai, meta2, fasta2, fai2 ->
            [meta, fasta, fai, meta2, fasta2, fai2, contig]
        }

    //
    // Investigate sequence discrepancies
    //
    COMPARECHR (ch_comparechr_input)

    ch_versions = ch_versions.mix(COMPARECHR.out.versions)

    ch_multiqc_files = ch_multiqc_files.mix(
        COMPARECHR.out.comparison.map { _meta, _meta2, _contig, report -> report }
    )

    emit:
    // TODO nf-core: edit emitted channels
    fai_comparison  = COMPAREFAI.out.comparison     // channel: [ val(meta), val(meta2), path(json) ]
    fai_differences = COMPAREFAI.out.differences    // channel: [ val(meta), val(meta2), path(tsv) ]
    dict_comparison  = COMPAREDICT.out.comparison   // channel: [ val(meta), val(meta2), path(json) ]
    dict_differences = COMPAREDICT.out.differences  // channel: [ val(meta), val(meta2), path(tsv) ]
    chr_comparison = COMPARECHR.out.comparison      // channel: [ val(meta), val(meta2), val(contig), path(json) ]
    multiqc_files   = ch_multiqc_files              // channel: [ path(json) ]

    versions        = ch_versions                   // channel: [ path(versions.yml) ]
}
