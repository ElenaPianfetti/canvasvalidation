// TODO nf-core: If in doubt look at other nf-core/subworkflows to see how we are doing things! :)
//               https://github.com/nf-core/modules/tree/master/subworkflows
//               You can also ask for help via your pull request or on the #subworkflows channel on the nf-core Slack workspace:
//               https://nf-co.re/join
// TODO nf-core: A subworkflow SHOULD import at least two modules
include { AWS_S3CP   } from '../../../modules/local/aws/s3cp'
include { AWS_S3SYNC as AWS_S3SYNC_GENOME } from '../../../modules/local/aws/s3sync'
include { AWS_S3SYNC as AWS_S3SYNC_CANVAS } from '../../../modules/local/aws/s3sync'
include { WGET       } from '../../../modules/nf-core/wget'
include { GUNZIP     } from '../../../modules/nf-core/gunzip'

workflow PREPARE_REFERENCES {

    take:
    // TODO nf-core: edit input (take) channels
    ch_samplesheet  // channel: [ val(meta) ]
    ref_dir         // val: Path to existing reference resources

    main:

    ch_versions = channel.empty()

    //
    // Load existing reference resources
    //
    if (ref_dir) {

        ch_fasta = ch_samplesheet.map { meta ->
            def fasta = file(
                "${ref_dir}/${meta.id}/Sequence/WholeGenomeFasta/genome.fa",
                checkIfExists: true
            )
            [meta, fasta]
        }

        ch_original_inputs = ch_samplesheet
            .filter { meta -> meta.role == 'original' }
            .map { meta ->
                def genome_size = file(
                    "${ref_dir}/${meta.id}/Sequence/WholeGenomeFasta/GenomeSize.xml",
                    checkIfExists: true
                )
                def kmer = file(
                    "${ref_dir}/${meta.id}/kmer.fa",
                    checkIfExists: true
                )
                def filter = file(
                    "${ref_dir}/${meta.id}/filter13.bed",
                    checkIfExists: true
                )

                [meta, genome_size, kmer, filter]
            }

        ch_auxiliary = ch_samplesheet
            .map { meta -> meta.assembly }
            .unique()
            .map { assembly ->
                def grc = file(
                    "${ref_dir}/GRC_${assembly}/Modeled_regions_for_${assembly}.tsv",
                    checkIfExists: true
                )
                def gap = file(
                    "${ref_dir}/UCSC_hg38/gap.txt",
                    checkIfExists: true
                )
                def centromeres = file(
                    "${ref_dir}/UCSC_hg38/centromeres.txt",
                    checkIfExists: true
                )
                def par = file(
                    "${projectDir}/bin/data/PAR_${assembly}.tsv",
                    checkIfExists: true
                )
                def male_ploidy = file(
                    "${projectDir}/bin/data/nf-core_ploidy/male.vcf",
                    checkIfExists: true
                )
                def female_ploidy = file(
                    "${projectDir}/bin/data/nf-core_ploidy/female.vcf",
                    checkIfExists: true
                )

                [assembly, grc, gap, centromeres, par, male_ploidy, female_ploidy]
            }

    } else {
        //
        // Determine download method for each reference
        //
        ch_downloads = ch_samplesheet
            .map { meta ->
                [meta, params.references[meta.assembly][meta.source]]
            }
            .branch { _meta, resource ->
                s3sync: resource.method == 's3sync'
                s3cp:   resource.method == 's3cp'
                wget:   resource.method == 'wget'
            }

        //
        // Download Illumina genome resources
        //
        AWS_S3SYNC_GENOME (
            ch_downloads.s3sync.map { meta, resource ->
                [meta, "${resource.url}WholeGenomeFasta/"]
            }
        )

        //
        // Download Illumina Canvas resources
        //
        AWS_S3SYNC_CANVAS (
            ch_downloads.s3sync.map { meta, resource ->
                [meta, resource.url]
            }
        )

        //
        // Download individual reference FASTAs from S3
        //
        AWS_S3CP (
            ch_downloads.s3cp.map { meta, resource ->
                [meta, resource.url, 'genome.fa']
            }
        )

        //
        // Download and decompress NCBI reference FASTAs
        //
        WGET (
            ch_downloads.wget.map { meta, resource ->
                [meta, resource.url, 'fa.gz']
            }
        )

        GUNZIP (
            WGET.out.outfile
        )

        //
        // Collect reference FASTAs
        //
        ch_fasta = AWS_S3SYNC_GENOME.out.directory
            .map { meta, directory ->
                [meta, directory.resolve('genome.fa')]
            }
            .mix(
                AWS_S3CP.out.file,
                GUNZIP.out.gunzip
            )

        //
        // Collect original Illumina input files
        //
        ch_original_inputs = AWS_S3SYNC_GENOME.out.directory
            .join(AWS_S3SYNC_CANVAS.out.directory)
            .filter { meta, _genome_dir, _canvas_dir -> meta.role == 'original' }
            .map { meta, genome_dir, canvas_dir ->
                [
                    meta,
                    genome_dir.resolve('GenomeSize.xml'),
                    canvas_dir.resolve('kmer.fa'),
                    canvas_dir.resolve('filter13.bed')
                ]
            }

        //
        // Collect software versions
        //
        ch_versions = ch_versions.mix(
            AWS_S3SYNC_GENOME.out.versions,
            AWS_S3SYNC_CANVAS.out.versions,
            AWS_S3CP.out.versions
        )

        //
        // Auxiliary resource downloads will be implemented next
        //
        ch_auxiliary = channel.empty()
    }

    emit:
    // TODO nf-core: edit emitted channels
    fasta           = ch_fasta           // channel: [ val(meta), path(fasta) ]
    original_inputs = ch_original_inputs // channel: [ val(meta), path(genome_size), path(kmer), path(filter) ]
    auxiliary       = ch_auxiliary       // channel: [ val(assembly), path(grc), path(gap), path(centromeres), path(par), path(male_ploidy), path(female_ploidy) ]

    versions = ch_versions                     // channel: [ versions.yml ]
}
