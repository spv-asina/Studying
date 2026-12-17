import std/[net, strutils, times]

proc readByte(socket: Socket, deadline: float): char =
  let remaining = int((deadline - epochTime()) * 1000)
  if remaining <= 0:
    raise newException(IOError, "read_timeout")
  let chunk = socket.recv(1, remaining)
  if chunk.len == 0:
    raise newException(IOError, "connection_closed")
  result = chunk[0]

proc readWireLine*(socket: Socket): string =
  let deadline = epochTime() + 5.0
  while true:
    let c = readByte(socket, deadline)
    if c == '\r':
      if readByte(socket, deadline) != '\n':
        raise newException(IOError, "CRLF_required")
      return result
    if c == '\n' or c == '\0' or ord(c) > 127:
      raise newException(IOError, "ASCII_and_CRLF_required")
    result.add(c)
    if result.len > 998:
      raise newException(IOError, "line_too_long")

proc writeWireLine*(socket: Socket, line: string) =
  if line.len > 998 or '\r' in line or '\n' in line:
    raise newException(ValueError, "invalid_output_line")
  socket.send(line & "\r\n")

proc parsePort*(text: string, allowZero = false): Port =
  let value = parseInt(text)
  if value < (if allowZero: 0 else: 1) or value > 65535:
    raise newException(ValueError, "invalid_port")
  result = Port(value)
