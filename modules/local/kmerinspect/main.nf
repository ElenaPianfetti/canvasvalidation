


process KMERINSPECT {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/samtools_python:a98c51995e9c5bbc' :
        'community.wave.seqera.io/library/samtools_python:40f587740a2a4cd3' }"

    input:
    tuple val(meta), val(meta2), val(mode), path(original_kmer, stageAs: 'original.fa'), path(generated_kmer, stageAs: 'generated.fa'), path(differences, stageAs: 'differences.tsv')

    output:

    tuple val(meta), val(meta2), val(mode), path("*.kmer_inspection.txt"), emit: inspection


    path "versions.yml", emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = "${meta.id}_vs_${meta2.id}_${mode}"
template 'kmerinspect.py'

    stub:
    prefix = "${meta.id}_vs_${meta2.id}_${mode}"

    """
    touch ${prefix}.kmer_inspection.txt

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
        samtools: \$(samtools --version | head -n 1 | sed 's/samtools //')
    END_VERSIONS
    """
}
