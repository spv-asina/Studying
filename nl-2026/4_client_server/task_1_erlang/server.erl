-module(server).
-export([main/0]).

main() ->
    Code = try run(init:get_plain_arguments())
    catch Class:Reason -> io:format(standard_error, "ERROR ~p:~p~n", [Class, Reason]), 1 end,
    halt(Code).

run([PortText, ReadyPath]) ->
    Port = list_to_integer(PortText),
    true = Port >= 0 andalso Port =< 65535,
    {ok, _} = application:ensure_all_started(crypto),
    {ok, Listener} = gen_tcp:listen(Port, [binary, {packet, line}, {packet_size, 1024},
        {active, false}, {reuseaddr, true}, {ip, {127,0,0,1}}]),
    try
        {ok, {_, BoundPort}} = inet:sockname(Listener),
        ok = file:write_file(ReadyPath, integer_to_binary(BoundPort)),
        io:format("READY port=~p~n", [BoundPort]),
        First = accept(Listener),
        try
            send(First, <<"WELCOME 1\n">>),
            Second = accept(Listener),
            try
                send(Second, <<"WELCOME 2\n">>),
                round(First, Second)
            after gen_tcp:close(Second) end
        after gen_tcp:close(First) end
    after gen_tcp:close(Listener) end;
run(_) -> throw("usage: erl -noshell -s server main -extra port ready.txt").

accept(Listener) ->
    case gen_tcp:accept(Listener, 15000) of
        {ok, Socket} -> Socket;
        {error, Why} -> throw({network, accept, Why})
    end.

send(Socket, Data) ->
    case gen_tcp:send(Socket, Data) of
        ok -> ok;
        {error, Why} -> throw({network, send, Why})
    end.

line(Socket) ->
    case gen_tcp:recv(Socket, 0, 10000) of
        {ok, Data} -> list_to_binary(string:trim(binary_to_list(Data), trailing, "\r\n"));
        {error, Why} -> throw({network, recv, Why})
    end.

hex(Data) ->
    iolist_to_binary([io_lib:format("~2.16.0b", [Byte]) || <<Byte>> <= Data]).

valid_hex(Data, Size) ->
    byte_size(Data) =:= Size andalso lists:all(fun(C) ->
        (C >= $0 andalso C =< $9) orelse (C >= $a andalso C =< $f)
    end, binary_to_list(Data)).

commit(Socket) ->
    case binary:split(line(Socket), <<" ">>, [global]) of
        [<<"COMMIT">>, Hash] ->
            case valid_hex(Hash, 64) of
                true -> Hash;
                false -> throw({protocol, bad_commit})
            end;
        _ -> throw({protocol, expected_commit})
    end.

reveal(Socket, Hash) ->
    case binary:split(line(Socket), <<" ">>, [global]) of
        [<<"REVEAL">>, Move, Nonce] ->
            Valid = lists:member(Move, [<<"r">>, <<"p">>, <<"s">>]) andalso valid_hex(Nonce, 32),
            case Valid andalso hex(crypto:hash(sha256, <<Move/binary, ":", Nonce/binary>>)) =:= Hash of
                true -> Move;
                false -> throw({protocol, bad_reveal})
            end;
        _ -> throw({protocol, expected_reveal})
    end.

outcome(Move, Move) -> <<"DRAW">>;
outcome(<<"r">>, <<"s">>) -> <<"WIN">>;
outcome(<<"s">>, <<"p">>) -> <<"WIN">>;
outcome(<<"p">>, <<"r">>) -> <<"WIN">>;
outcome(_, _) -> <<"LOSE">>.

round(First, Second) ->
    try
        Hash1 = commit(First),
        Hash2 = commit(Second),
        send(First, <<"REVEAL\n">>),
        send(Second, <<"REVEAL\n">>),
        Move1 = reveal(First, Hash1),
        Move2 = reveal(Second, Hash2),
        Result1 = outcome(Move1, Move2),
        Result2 = outcome(Move2, Move1),
        send(First, [<<"RESULT ">>, Result1, <<" ">>, Move1, <<" ">>, Move2, <<"\n">>]),
        send(Second, [<<"RESULT ">>, Result2, <<" ">>, Move2, <<" ">>, Move1, <<"\n">>]),
        io:format("ROUND ~s ~s -> ~s ~s~n", [Move1, Move2, Result1, Result2]),
        0
    catch throw:Reason ->
        Label = case Reason of {protocol, Name} -> atom_to_binary(Name, utf8); _ -> <<"connection_error">> end,
        gen_tcp:send(First, [<<"ERROR ">>, Label, <<"\n">>]),
        gen_tcp:send(Second, [<<"ERROR ">>, Label, <<"\n">>]),
        io:format("ROUND_ABORT ~p~n", [Reason]),
        2
    end.
