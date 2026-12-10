


process PLOIDYCOMPARE {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/python:3.12.16--64dc48bb3d8aadc1' :
        'community.wave.seqera.io/library/python:3.12.16--c63e48ffd171dfa7' }"

    input:
    tuple val(meta), path(original_male, stageAs: 'original_male.vcf'), path(original_female, stageAs: 'original_female.vcf')
    tuple val(meta2), path(generated_male, stageAs: 'generated_male.vcf'), path(generated_female, stageAs: 'generated_female.vcf')

    output:

    tuple val(meta), val(meta2), path("*.ploidy_comparison_mqc.json"), emit: comparison
    tuple val(meta), val(meta2), path("*.ploidy_comparison.txt")     , emit: report
    tuple val(meta), val(meta2), path("*.ploidy_differences.tsv")    , emit: differences


    path "versions.yml"                                            , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = task.ext.prefix ?: "${meta.id}_vs_${meta2.id}"
    normalize_names = task.ext.normalize_names ?: false
template 'ploidycompare.py'

    stub:
    prefix = task.ext.prefix ?: "${meta.id}_vs_${meta2.id}"

    """
    touch ${prefix}.ploidy_comparison_mqc.json
    touch ${prefix}.ploidy_comparison.txt
    touch ${prefix}.ploidy_differences.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
    END_VERSIONS
    """
}
