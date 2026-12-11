process COMPARECHR {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/samtools_python:a98c51995e9c5bbc' :
        'community.wave.seqera.io/library/samtools_python:40f587740a2a4cd3' }"

    input:
    tuple (
        val(meta),
        path(original_fasta, stageAs: 'original.fa'),
        path(original_fai, stageAs: 'original.fa.fai'),
        val(meta2),
        path(candidate_fasta, stageAs: 'candidate.fa'),
        path(candidate_fai, stageAs: 'candidate.fa.fai'),
        val(contig)
    )

    output:

    tuple val(meta), val(meta2), val(contig), path("*.chr_mqc.json"), emit: comparison


    path "versions.yml", emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = "${meta.id}_vs_${meta2.id}_${contig}"
    template 'comparechr.py'

    stub:
    prefix = "${meta.id}_vs_${meta2.id}_${contig}"

    """
    touch ${prefix}.chr_mqc.json

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
        samtools: \$(samtools --version-only | cut -d '+' -f 1)
    END_VERSIONS
    """
}
