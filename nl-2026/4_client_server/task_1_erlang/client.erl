-module(client).
-export([main/0]).

main() ->
    Code = try run(init:get_plain_arguments())
    catch Class:Reason -> io:format(standard_error, "ERROR ~p:~p~n", [Class, Reason]), 1 end,
    halt(Code).

run([Port, Move]) -> run([Port, Move, "normal"]);
run([PortText, MoveText, Mode]) ->
    Port = list_to_integer(PortText),
    true = Port > 0 andalso Port =< 65535,
    Move = list_to_binary(MoveText),
    true = lists:member(Move, [<<"r">>, <<"p">>, <<"s">>]),
    true = lists:member(Mode, ["normal", "tamper"]),
    {ok, _} = application:ensure_all_started(crypto),
    Nonce = hex(crypto:strong_rand_bytes(16)),
    Hash = hex(crypto:hash(sha256, <<Move/binary, ":", Nonce/binary>>)),
    {ok, Socket} = gen_tcp:connect({127,0,0,1}, Port,
        [binary, {packet, line}, {packet_size, 1024}, {active, false}], 5000),
    try
        case line(Socket) of <<"WELCOME ", _/binary>> -> ok; _ -> throw(bad_welcome) end,
        ok = gen_tcp:send(Socket, [<<"COMMIT ">>, Hash, <<"\n">>]),
        io:format("COMMIT ~s~n", [Hash]),
        case line(Socket) of
            <<"REVEAL">> ->
                SentMove = case Mode of "normal" -> Move; "tamper" -> changed(Move) end,
                ok = gen_tcp:send(Socket, [<<"REVEAL ">>, SentMove, <<" ">>, Nonce, <<"\n">>]),
                io:format("REVEAL ~s~n", [SentMove]),
                result(line(Socket));
            Message -> result(Message)
        end
    after gen_tcp:close(Socket) end;
run(_) -> throw("usage: erl -noshell -s client main -extra port r|p|s [tamper]").

line(Socket) ->
    case gen_tcp:recv(Socket, 0, 15000) of
        {ok, Data} -> list_to_binary(string:trim(binary_to_list(Data), trailing, "\r\n"));
        {error, Why} -> throw({network, Why})
    end.

hex(Data) ->
    iolist_to_binary([io_lib:format("~2.16.0b", [Byte]) || <<Byte>> <= Data]).

changed(<<"r">>) -> <<"p">>;
changed(<<"p">>) -> <<"s">>;
changed(<<"s">>) -> <<"r">>.

result(<<"RESULT ", _/binary>> = Message) -> io:format("~s~n", [Message]), 0;
result(<<"ERROR ", _/binary>> = Message) -> io:format("~s~n", [Message]), 2;
result(Message) -> throw({unexpected_response, Message}).
