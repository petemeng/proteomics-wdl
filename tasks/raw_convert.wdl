version 1.0

## 格式转换: .raw -> .mzML

task RawConvert {
    input {
        File raw_file
        String docker_image
    }

    String output_name = sub(basename(raw_file), "\\.raw$", ".mzML")

    command <<<
        ThermoRawFileParser \
            -i=~{raw_file} \
            -o=. \
            -f=2
    >>>

    output {
        File mzml_output = output_name
    }

    runtime {
        docker: docker_image
        memory: "4G"
        cpu: 2
        disks: "local-disk 50 HDD"
    }
}
