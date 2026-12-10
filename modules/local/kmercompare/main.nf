


process KMERCOMPARE {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/samtools_python:a98c51995e9c5bbc' :
        'community.wave.seqera.io/library/samtools_python:40f587740a2a4cd3' }"

    input:
    tuple val(meta), path(original_kmer, stageAs: 'original.fa')
    tuple val(meta2), val(mode), path(generated_kmer, stageAs: 'generated.fa')

    output:

    tuple val(meta), val(meta2), val(mode), path("*.kmer_mqc.json"), emit: comparison
    tuple val(meta), val(meta2), val(mode), path("*.kmer_contigs.tsv"), emit: contigs
    tuple val(meta), val(meta2), val(mode), path("*.kmer_differences.tsv"), emit: differences
    tuple val(meta), val(meta2), val(mode), path("*.kmer_unmatched_contigs.tsv"), emit: unmatched_contigs


    path "versions.yml", emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = "${meta.id}_vs_${meta2.id}_${mode}"
    scope = task.ext.scope ?: 'primary'
    max_diffs = task.ext.max_diffs != null ? task.ext.max_diffs : 5
template 'kmercompare.py'

    stub:
    prefix = "${meta.id}_vs_${meta2.id}_${mode}"

    """
    touch ${prefix}.kmer_mqc.json
    touch ${prefix}.kmer_contigs.tsv
    touch ${prefix}.kmer_differences.tsv
    touch ${prefix}.kmer_unmatched_contigs.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
        samtools: \$(samtools --version | head -n 1 | sed 's/samtools //')
    END_VERSIONS
    """
}
