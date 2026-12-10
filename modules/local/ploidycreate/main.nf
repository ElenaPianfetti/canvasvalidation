


process PLOIDYCREATE {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/python:3.12.16--64dc48bb3d8aadc1' :
        'community.wave.seqera.io/library/python:3.12.16--c63e48ffd171dfa7' }"

    input:
    tuple val(meta), path(fai, stageAs: 'genome.fa.fai'), path(par, stageAs: 'par.tsv')

    output:

    tuple val(meta), path("ploidy_male.vcf"), path("ploidy_female.vcf"), emit: ploidy


    path "versions.yml"                                              , emit: versions
    when:
    task.ext.when == null || task.ext.when

    script:
template 'ploidycreate.py'

    stub:

    """
    touch ploidy_male.vcf
    touch ploidy_female.vcf

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
    END_VERSIONS
    """
}
