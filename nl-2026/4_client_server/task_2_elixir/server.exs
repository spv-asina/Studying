defmodule CRTServer do
  def main([port_text, count_text, ready_path]) do
    port = String.to_integer(port_text)
    count = String.to_integer(count_text)
    if port < 0 or port > 65_535 or count < 1 or count > 100, do: raise("invalid port or request count")
    {:ok, listener} = :gen_tcp.listen(port, [:binary, packet: :line, packet_size: 256,
      active: false, reuseaddr: true, ip: {127, 0, 0, 1}])
    try do
      {:ok, {_, bound_port}} = :inet.sockname(listener)
      File.write!(ready_path, Integer.to_string(bound_port))
      IO.puts("READY port=#{bound_port}")
      serve(listener, count)
    after
      :gen_tcp.close(listener)
    end
  end

  def main(_), do: raise("usage: elixir server.exs port request_count ready.txt")

  defp serve(_, 0), do: :ok
  defp serve(listener, count) do
    case :gen_tcp.accept(listener, 15_000) do
      {:ok, socket} ->
        try do
          reply = case :gen_tcp.recv(socket, 0, 5_000) do
            {:ok, data} -> solve(String.trim(data))
            {:error, _} -> "ERROR incomplete_request"
          end
          :gen_tcp.send(socket, reply <> "\n")
          IO.puts(reply)
        after
          :gen_tcp.close(socket)
        end
        serve(listener, count - 1)
      {:error, reason} -> raise("accept failed: #{inspect(reason)}")
    end
  end

  defp solve(line) do
    case String.split(line) do
      ["CRT", a_text, m_text, b_text, n_text] ->
        values = Enum.map([a_text, m_text, b_text, n_text], &Integer.parse/1)
        case values do
          [{a, ""}, {m, ""}, {b, ""}, {n, ""}] -> calculate(a, m, b, n)
          _ -> "ERROR integer_expected"
        end
      _ -> "ERROR expected_CRT_a_m_b_n"
    end
  end

  defp calculate(a, m, b, n) do
    cond do
      m not in 2..100 or n not in 2..100 -> "ERROR module_out_of_range"
      a < 0 or a >= m or b < 0 or b >= n -> "ERROR residue_out_of_range"
      gcd(m, n) != 1 -> "ERROR modules_not_coprime"
      true ->
        k = Enum.find(0..(n - 1), fn index -> rem(a + index * m, n) == b end)
        "OK x=#{a + k * m} modulus=#{m * n}"
    end
  end

  defp gcd(a, 0), do: a
  defp gcd(a, b), do: gcd(b, rem(a, b))
end

try do
  CRTServer.main(System.argv())
rescue
  error ->
    IO.puts(:stderr, "ERROR #{Exception.message(error)}")
    System.halt(1)
end
