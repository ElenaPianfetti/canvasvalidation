// TODO nf-core: If in doubt look at other nf-core/subworkflows to see how we are doing things! :)
//               https://github.com/nf-core/modules/tree/master/subworkflows
//               You can also ask for help via your pull request or on the #subworkflows channel on the nf-core Slack workspace:
//               https://nf-co.re/join
// TODO nf-core: A subworkflow SHOULD import at least two modules

include { COMPAREFAI } from '../../../modules/local/comparefai/main'
include { COMPAREDICT } from '../../../modules/local/comparedict/main'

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

    emit:
    // TODO nf-core: edit emitted channels
    fai_comparison  = COMPAREFAI.out.comparison     // channel: [ val(meta), val(meta2), path(json) ]
    fai_differences = COMPAREFAI.out.differences    // channel: [ val(meta), val(meta2), path(tsv) ]
    dict_comparison  = COMPAREDICT.out.comparison   // channel: [ val(meta), val(meta2), path(json) ]
    dict_differences = COMPAREDICT.out.differences  // channel: [ val(meta), val(meta2), path(tsv) ]
    multiqc_files   = ch_multiqc_files              // channel: [ path(json) ]

    versions        = ch_versions                   // channel: [ path(versions.yml) ]
}
