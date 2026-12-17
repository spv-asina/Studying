open System
open System.IO
open System.Globalization

let parseUnsigned label (text: string) =
    match UInt32.TryParse(text.Trim(), NumberStyles.None, CultureInfo.InvariantCulture) with
    | true, value -> value
    | _ -> failwith (sprintf "Некорректное значение %s: %s" label text)

let readNotes path =
    let lines = File.ReadAllLines(path)
    if lines.Length = 0 || lines.[0].Trim() <> "note,duration" then
        failwith "Первая строка должна содержать заголовок note,duration"
    [| for index in 1 .. lines.Length - 1 do
           let line = lines.[index].Trim()
           if line <> "" then
               let fields = line.Split(',')
               if fields.Length <> 2 then
                   failwith (sprintf "Строка %d: ожидаются два числа через запятую" (index + 1))
               let note = parseUnsigned "note" fields.[0]
               let duration = parseUnsigned "duration" fields.[1]
               if note > 127u then
                   failwith (sprintf "Строка %d: номер ноты должен быть от 0 до 127" (index + 1))
               if duration = 0u || duration > 0x0FFFFFFFu then
                   failwith (sprintf "Строка %d: длительность должна быть от 1 до 268435455" (index + 1))
               yield byte note, duration |]

let addVariableLength (buffer: ResizeArray<byte>) value =
    let encoded = ResizeArray<byte>()
    let mutable rest = value
    encoded.Add(byte (rest &&& 0x7Fu))
    rest <- rest >>> 7
    while rest <> 0u do
        encoded.Insert(0, byte ((rest &&& 0x7Fu) ||| 0x80u))
        rest <- rest >>> 7
    buffer.AddRange(encoded)

let writeUInt16 (stream: Stream) (value: uint16) =
    stream.WriteByte(byte (value >>> 8))
    stream.WriteByte(byte (value &&& 255us))

let writeUInt32 (stream: Stream) (value: uint32) =
    for shift in [24; 16; 8; 0] do
        stream.WriteByte(byte ((value >>> shift) &&& 255u))

let writeMidi path (notes: (byte * uint32) array) =
    let track = ResizeArray<byte>()
    track.AddRange([| 0uy; 255uy; 81uy; 3uy; 7uy; 161uy; 32uy |])
    for note, duration in notes do
        track.AddRange([| 0uy; 144uy; note; 64uy |])
        addVariableLength track duration
        track.AddRange([| 128uy; note; 0uy |])
    track.AddRange([| 0uy; 255uy; 47uy; 0uy |])
    use output = File.Create(path)
    output.Write([| 77uy; 84uy; 104uy; 100uy |], 0, 4)
    writeUInt32 output 6u
    writeUInt16 output 0us
    writeUInt16 output 1us
    writeUInt16 output 480us
    output.Write([| 77uy; 84uy; 114uy; 107uy |], 0, 4)
    writeUInt32 output (uint32 track.Count)
    let body = track.ToArray()
    output.Write(body, 0, body.Length)

let main (args: string array) =
    if args.Length <> 2 then
        eprintfn "Запуск: dotnet fsi --exec main.fsx input.csv output.mid"
        2
    else
        try
            if Path.GetFullPath(args.[0]) = Path.GetFullPath(args.[1]) then
                failwith "Входной и выходной файлы должны различаться"
            let notes = readNotes args.[0]
            writeMidi args.[1] notes
            let ticks = notes |> Array.sumBy (fun (_, duration) -> int64 duration)
            printfn "Нот: %d" notes.Length
            printfn "Длительность: %d тиков" ticks
            printfn "MIDI type 0; одна дорожка; канал 1; PPQN 480; темп 120 BPM; velocity 64"
            printfn "Сохранено: %s" args.[1]
            0
        with error ->
            eprintfn "Ошибка: %s" error.Message
            1

exit (main (fsi.CommandLineArgs |> Array.skip 1))
