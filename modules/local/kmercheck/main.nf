


process KMERCHECK {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/samtools_python:a98c51995e9c5bbc' :
        'community.wave.seqera.io/library/samtools_python:40f587740a2a4cd3' }"

    input:
    tuple val(meta), val(meta2), val(mode), path(fasta, stageAs: 'genome.fa'), path(differences, stageAs: 'differences.tsv')

    output:

    tuple val(meta), val(meta2), val(mode), path("*.kmer_check.txt"), emit: report
    tuple val(meta), val(meta2), val(mode), path("*.kmer_check.tsv"), emit: results


    path "versions.yml", emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = "${meta.id}_vs_${meta2.id}_${mode}"
    kmer_length = task.ext.kmer_length != null ? task.ext.kmer_length : 35
    max_hits = task.ext.max_hits != null ? task.ext.max_hits : 20
template 'kmercheck.py'

    stub:
    prefix = "${meta.id}_vs_${meta2.id}_${mode}"

    """
    touch ${prefix}.kmer_check.txt
    touch ${prefix}.kmer_check.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
        samtools: \$(samtools --version | head -n 1 | sed 's/samtools //')
    END_VERSIONS
    """
}
