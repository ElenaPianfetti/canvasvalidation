// TODO nf-core: If in doubt look at other nf-core/subworkflows to see how we are doing things! :)
//               https://github.com/nf-core/modules/tree/master/subworkflows
//               You can also ask for help via your pull request or on the #subworkflows channel on the nf-core Slack workspace:
//               https://nf-co.re/join
// TODO nf-core: A subworkflow SHOULD import at least two modules
include { GENOMESIZECREATE   } from '../../../modules/local/genomesizecreate/main'
include { GENOMESIZEANNOTATE } from '../../../modules/local/genomesizeannotate/main'
include { GENOMESIZECOMPARE  } from '../../../modules/local/genomesizecompare/main'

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
    multiqc_files = ch_multiqc_files
    versions      = ch_versions
}
