


process AWS_S3CP {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
    ? 'oras://community.wave.seqera.io/library/awscli:2.43.2--d8de28537dea4de6'
    : 'community.wave.seqera.io/library/awscli:2.43.2--a9829557aee4db0a' }"

    input:
    tuple val(meta), val(url), val(filename)

    output:

    tuple val(meta), path("${filename}"), emit: file

    path "versions.yml"           , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
"""
    aws s3 cp\\
        "${url}" \\
        "${filename}" \\
        $args

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        awscli: \$(aws --version 2>&1 | sed 's|aws-cli/||; s/ .*//')
    END_VERSIONS
    """

    stub:

    """
    touch "${filename}"

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        awscli: \$(aws --version 2>&1 | sed 's|aws-cli/||; s/ .*//')
    END_VERSIONS
    """
}
