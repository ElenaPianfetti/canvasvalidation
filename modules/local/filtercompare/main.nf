


process FILTERCOMPARE {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/python:3.12.16--64dc48bb3d8aadc1' :
        'community.wave.seqera.io/library/python:3.12.16--c63e48ffd171dfa7' }"

    input:
    tuple val(meta), path(original_bed, stageAs: 'original.bed')
    tuple val(meta2), path(generated_bed, stageAs: 'generated.bed')

    output:

    tuple val(meta), val(meta2), path("*.filter_comparison_mqc.json"), emit: comparison
    tuple val(meta), val(meta2), path("*.filter_comparison.txt")     , emit: report
    tuple val(meta), val(meta2), path("*.filter_differences.tsv")    , emit: differences


    path "versions.yml"                                            , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = task.ext.prefix ?: "${meta.id}_vs_${meta2.id}"
template 'filtercompare.py'

    stub:
    prefix = task.ext.prefix ?: "${meta.id}_vs_${meta2.id}"

    """
    touch ${prefix}.filter_comparison_mqc.json
    touch ${prefix}.filter_comparison.txt
    touch ${prefix}.filter_differences.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
    END_VERSIONS
    """
}
