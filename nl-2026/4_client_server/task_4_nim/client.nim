import std/[net, os, strutils]
import smtp_common

proc expect(socket: Socket, code: string): string =
  result = readWireLine(socket)
  echo "S " & result
  if not result.startsWith(code & " "):
    raise newException(IOError, "unexpected_response")

proc command(socket: Socket, text, code: string) =
  echo "C " & text
  writeWireLine(socket, text)
  discard expect(socket, code)

proc messageLines(path: string): seq[string] =
  var text = readFile(path).replace("\r\n", "\n")
  if text.len > 65536:
    raise newException(ValueError, "message_too_large")
  for c in text:
    if ord(c) > 127 or c == '\0' or c == '\r':
      raise newException(ValueError, "ASCII_message_required")
  if text.len == 0:
    return @[]
  if text.endsWith("\n"):
    text.setLen(text.len - 1)
  result = text.split('\n')
  for line in result:
    if line.len + (if line.startsWith("."): 1 else: 0) > 998:
      raise newException(ValueError, "line_too_long")

proc main(): int =
  let arguments = commandLineParams()
  if arguments.len < 2 or arguments.len > 3:
    raise newException(ValueError, "usage: smtp_client port message.txt [normal|bad-order|incomplete]")
  let port = parsePort(arguments[0])
  let mode = if arguments.len == 3: arguments[2] else: "normal"
  if mode notin ["normal", "bad-order", "incomplete"]:
    raise newException(ValueError, "invalid_mode")
  let lines = messageLines(arguments[1])
  let socket = newSocket(buffered = false)
  try:
    socket.connect("127.0.0.1", port, 5000)
    discard expect(socket, "220")
    if mode == "bad-order":
      command(socket, "DATA", "503")
      command(socket, "QUIT", "221")
      return 2
    command(socket, "HELO client.localhost", "250")
    command(socket, "MAIL FROM:<pavel@localhost>", "250")
    command(socket, "RCPT TO:<receiver@localhost>", "250")
    command(socket, "DATA", "354")
    for line in lines:
      writeWireLine(socket, (if line.startsWith("."): "." else: "") & line)
    echo "C BODY lines=" & $lines.len
    if mode == "incomplete":
      echo "DISCONNECT before final dot"
      return 0
    command(socket, ".", "250")
    command(socket, "QUIT", "221")
    result = 0
  finally:
    socket.close()

try:
  quit(main())
except CatchableError as error:
  stderr.writeLine("ERROR " & error.msg)
  quit(1)
