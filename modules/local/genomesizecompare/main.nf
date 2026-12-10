


process GENOMESIZECOMPARE {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/python:3.12.16--64dc48bb3d8aadc1' :
        'community.wave.seqera.io/library/python:3.12.16--c63e48ffd171dfa7' }"

    input:
    tuple val(meta), path(original_xml, stageAs: 'original.xml')
    tuple val(meta2), path(candidate_xml, stageAs: 'candidate.xml')

    output:

    tuple val(meta), val(meta2), path("*.genomesize_mqc.json")       , emit: comparison
    tuple val(meta), val(meta2), path("*.genomesize_differences.tsv"), emit: differences


    path "versions.yml"                                             , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = "${meta.id}_vs_${meta2.id}"
    normalize_names = task.ext.normalize_names ? 'True' : 'False'
template 'genomesizecompare.py'

    stub:
    prefix = "${meta.id}_vs_${meta2.id}"

    """
    touch ${prefix}.genomesize_mqc.json
    touch ${prefix}.genomesize_differences.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
    END_VERSIONS
    """
}
