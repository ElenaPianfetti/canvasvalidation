


process FILTERANNOTATE {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/python:3.12.16--64dc48bb3d8aadc1' :
        'community.wave.seqera.io/library/python:3.12.16--c63e48ffd171dfa7' }"

    input:
    tuple val(meta), path(filter, stageAs: 'filter.bed'), path(annotation, stageAs: 'annotation.tsv'), val(format)

    output:

    tuple val(meta), val(format), path("*.filter_annotation_mqc.json")     , emit: comparison
    tuple val(meta), val(format), path("*.filter_annotation.txt")          , emit: report
    tuple val(meta), val(format), path("*.filter_annotation_intervals.tsv"), emit: intervals
    tuple val(meta), val(format), path("*.filter_annotation_summary.tsv")  , emit: summary


    path "versions.yml"                                                   , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = task.ext.prefix ?: "${meta.id}_${format}"
    categories_json = groovy.json.JsonOutput.toJson(task.ext.categories ?: [])
template 'filterannotate.py'

    stub:
    prefix = task.ext.prefix ?: "${meta.id}_${format}"

    """
    touch ${prefix}.filter_annotation_mqc.json
    touch ${prefix}.filter_annotation.txt
    touch ${prefix}.filter_annotation_intervals.tsv
    touch ${prefix}.filter_annotation_summary.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
    END_VERSIONS
    """
}
