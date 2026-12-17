defmodule CRTClient do
  def main([port_text, a, m, b, n]) do
    port = String.to_integer(port_text)
    if port < 1 or port > 65_535, do: raise("invalid port")
    values = [a, m, b, n]
    if Enum.any?(values, &String.contains?(&1, ["\r", "\n", " ", "\t"])), do: raise("arguments must be single tokens")
    {:ok, socket} = :gen_tcp.connect({127, 0, 0, 1}, port,
      [:binary, packet: :line, packet_size: 512, active: false], 5_000)
    try do
      :ok = :gen_tcp.send(socket, "CRT " <> Enum.join(values, " ") <> "\n")
      {:ok, data} = :gen_tcp.recv(socket, 0, 5_000)
      reply = String.trim(data)
      IO.puts(reply)
      if String.starts_with?(reply, "ERROR "), do: 2, else: 0
    after
      :gen_tcp.close(socket)
    end
  end

  def main(_), do: raise("usage: elixir client.exs port a m b n")
end

code = try do
  CRTClient.main(System.argv())
rescue
  error ->
    IO.puts(:stderr, "ERROR #{Exception.message(error)}")
    1
end
System.halt(code)
