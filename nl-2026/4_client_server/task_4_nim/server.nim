import std/[net, nativesockets, os, strutils]
import smtp_common

proc validAddress(command, prefix: string): bool =
  if not command.toUpperAscii().startsWith(prefix) or not command.endsWith(">"):
    return false
  let address = command[prefix.len ..< command.len - 1]
  if address.len < 3 or address.len > 254 or address.count('@') != 1:
    return false
  for c in address:
    if c notin {'a'..'z', 'A'..'Z', '0'..'9', '.', '_', '-', '+', '@'}:
      return false
  result = address[0] != '@' and address[^1] != '@'

proc receiveData(socket: Socket): string =
  while true:
    var line = readWireLine(socket)
    if line == ".":
      return result
    if line.startsWith("."):
      line = line[1 .. ^1]
    if result.len + line.len + 2 > 65536:
      raise newException(ValueError, "message_too_large")
    result.add(line & "\r\n")

proc saveMessage(directory, contents: string): string =
  var number = 1
  while true:
    result = directory / ("message_" & align($number, 3, '0') & ".eml")
    if not fileExists(result) and not dirExists(result):
      break
    inc number
  let temporary = result & ".tmp"
  if fileExists(temporary) or dirExists(temporary):
    raise newException(IOError, "temporary_file_exists")
  try:
    writeFile(temporary, contents)
    moveFile(temporary, result)
  except:
    if fileExists(temporary):
      removeFile(temporary)
    raise

proc session(socket: Socket, directory: string) =
  var stage = 0
  writeWireLine(socket, "220 localhost ready")
  while true:
    let command = readWireLine(socket)
    let upper = command.toUpperAscii()
    if upper == "QUIT":
      writeWireLine(socket, "221 bye")
      return
    elif upper.startsWith("HELO "):
      if stage != 0:
        writeWireLine(socket, "503 wrong command order")
      elif command.len <= 5 or ' ' in command[5 .. ^1]:
        writeWireLine(socket, "501 invalid HELO")
      else:
        stage = 1
        writeWireLine(socket, "250 localhost")
    elif upper.startsWith("MAIL FROM:"):
      if stage != 1:
        writeWireLine(socket, "503 wrong command order")
      elif not validAddress(command, "MAIL FROM:<"):
        writeWireLine(socket, "501 invalid sender")
      else:
        stage = 2
        writeWireLine(socket, "250 sender accepted")
    elif upper.startsWith("RCPT TO:"):
      if stage != 2:
        writeWireLine(socket, "503 wrong command order")
      elif not validAddress(command, "RCPT TO:<"):
        writeWireLine(socket, "501 invalid recipient")
      else:
        stage = 3
        writeWireLine(socket, "250 recipient accepted")
    elif upper == "DATA":
      if stage != 3:
        writeWireLine(socket, "503 wrong command order")
      else:
        writeWireLine(socket, "354 end with a dot")
        let contents = receiveData(socket)
        let saved = saveMessage(directory, contents)
        stage = 4
        writeWireLine(socket, "250 stored " & extractFilename(saved))
        echo "ACCEPTED " & extractFilename(saved) & " bytes=" & $contents.len
    else:
      writeWireLine(socket, "500 unsupported command")

proc main() =
  let arguments = commandLineParams()
  if arguments.len != 4:
    raise newException(ValueError, "usage: smtp_server port session_count output_dir ready.txt")
  let port = parsePort(arguments[0], true)
  let count = parseInt(arguments[1])
  if count < 1 or count > 100:
    raise newException(ValueError, "invalid_session_count")
  createDir(arguments[2])
  let listener = newSocket(buffered = false)
  try:
    listener.setSockOpt(OptReuseAddr, true)
    listener.bindAddr(port, "127.0.0.1")
    listener.listen()
    let bound = listener.getLocalAddr()[1]
    writeFile(arguments[3], $int(bound))
    echo "READY port=" & $int(bound)
    for index in 0 ..< count:
      var ready = @[listener.getFd()]
      if selectRead(ready, 15000) <= 0:
        raise newException(IOError, "accept_timeout")
      var socket: Socket
      listener.accept(socket, flags = {})
      try:
        session(socket, arguments[2])
      except CatchableError as error:
        echo "REJECTED " & error.msg
        try:
          writeWireLine(socket, "500 invalid or incomplete request")
        except CatchableError:
          discard
      finally:
        socket.close()
    echo "DONE sessions=" & $count
  finally:
    listener.close()

try:
  main()
except CatchableError as error:
  stderr.writeLine("ERROR " & error.msg)
  quit(1)
