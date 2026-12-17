const BASE64_ALPHABET = codeunits("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/")

function encode_base64(data::Vector{UInt8})
    output = IOBuffer()
    index = 1
    while index <= length(data)
        remaining = length(data) - index + 1
        value = UInt32(data[index]) << 16
        if remaining >= 2
            value |= UInt32(data[index + 1]) << 8
        end
        if remaining >= 3
            value |= UInt32(data[index + 2])
        end
        write(output, BASE64_ALPHABET[Int((value >> 18) & 0x3f) + 1])
        write(output, BASE64_ALPHABET[Int((value >> 12) & 0x3f) + 1])
        write(output, remaining >= 2 ? BASE64_ALPHABET[Int((value >> 6) & 0x3f) + 1] : UInt8('='))
        write(output, remaining >= 3 ? BASE64_ALPHABET[Int(value & 0x3f) + 1] : UInt8('='))
        index += 3
    end
    return String(take!(output))
end

function make_pem(data::Vector{UInt8})
    encoded = encode_base64(data)
    output = IOBuffer()
    println(output, "-----BEGIN CERTIFICATE-----")
    for index in 1:64:lastindex(encoded)
        println(output, SubString(encoded, index, min(index + 63, lastindex(encoded))))
    end
    println(output, "-----END CERTIFICATE-----")
    return String(take!(output))
end

function main(args)
    if length(args) != 2
        println(stderr, "Запуск: julia main.jl input.der output.pem")
        return 2
    end
    try
        input, output = args
        if abspath(input) == abspath(output)
            error("Входной и выходной файлы должны различаться")
        end
        data = read(input)
        if isempty(data)
            error("Входной файл пуст")
        end
        write(output, make_pem(data))
        println("Исходных байтов: ", length(data))
        println("Строк Base64: ", cld(4 * cld(length(data), 3), 64))
        println("Сохранено: ", output)
        return 0
    catch exception
        print(stderr, "Ошибка: ")
        showerror(stderr, exception)
        println(stderr)
        return 1
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(main(ARGS))
end
