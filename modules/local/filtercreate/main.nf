


process FILTERCREATE {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/python:3.12.16--64dc48bb3d8aadc1' :
        'community.wave.seqera.io/library/python:3.12.16--c63e48ffd171dfa7' }"

    input:
    tuple val(meta), path(modelled_regions, stageAs: 'modelled_regions.tsv')

    output:

    tuple val(meta), path("filter13*.bed"), emit: bed


    path "versions.yml"                  , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    all_regions = task.ext.all_regions ?: false
    output_name = all_regions ? 'filter13_extended.bed' : 'filter13.bed'
template 'filtercreate.py'

    stub:
    all_regions = task.ext.all_regions ?: false
    output_name = all_regions ? 'filter13_extended.bed' : 'filter13.bed'

    """
    touch ${output_name}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
    END_VERSIONS
    """
}
