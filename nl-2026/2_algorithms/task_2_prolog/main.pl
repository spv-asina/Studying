:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- initialization(main, main).

valid_word(Codes) :-
    length(Codes, Length), Length >= 1, Length =< 12,
    forall(member(Code, Codes), (Code >= 65, Code =< 90)).

leading([Letter, _ | _], Letter).
make_pair(Letter, Letter-_).

choose_digit(Letter, Pairs, Leading, Used, NextUsed, Digit) :-
    memberchk(Letter-Digit, Pairs),
    ( var(Digit) ->
        between(0, 9, Digit),
        \+ memberchk(Digit, Used),
        ( memberchk(Letter, Leading) -> Digit =\= 0 ; true ),
        NextUsed = [Digit | Used]
    ; NextUsed = Used
    ).

bind_digit(Letter, Value, Pairs, Leading, Used, NextUsed) :-
    memberchk(Letter-Digit, Pairs),
    ( var(Digit) ->
        \+ memberchk(Value, Used),
        ( memberchk(Letter, Leading) -> Value =\= 0 ; true ),
        Digit = Value,
        NextUsed = [Value | Used]
    ; Digit =:= Value, NextUsed = Used
    ).

pop_digit([], [], 0, _, _, Used, Used).
pop_digit([Letter | Rest], Rest, Digit, Pairs, Leading, Used, NextUsed) :-
    choose_digit(Letter, Pairs, Leading, Used, NextUsed, Digit).

columns([], [], [], 0, _, _, Used, Used).
columns(Left, Right, [Letter | Result], Carry, Pairs, Leading, Used, LastUsed) :-
    pop_digit(Left, LeftRest, X, Pairs, Leading, Used, Used1),
    pop_digit(Right, RightRest, Y, Pairs, Leading, Used1, Used2),
    Sum is X + Y + Carry,
    Digit is Sum mod 10,
    NextCarry is Sum // 10,
    bind_digit(Letter, Digit, Pairs, Leading, Used2, Used3),
    columns(LeftRest, RightRest, Result, NextCarry, Pairs, Leading, Used3, LastUsed).

word_value(Codes, Pairs, Value) :- word_value(Codes, Pairs, 0, Value).
word_value([], _, Value, Value).
word_value([Letter | Rest], Pairs, Acc, Value) :-
    memberchk(Letter-Digit, Pairs),
    Next is Acc * 10 + Digit,
    word_value(Rest, Pairs, Next, Value).

print_pairs([]).
print_pairs([Letter-Digit | Rest]) :-
    char_code(Char, Letter),
    format('~w=~d', [Char, Digit]),
    ( Rest = [] -> true ; write(' '), print_pairs(Rest) ).

run :-
    read_string(user_input, _, Text),
    split_string(Text, " \t\r\n", " \t\r\n", Words),
    ( Words = [_, _, _], maplist(string_codes, Words, [AC, BC, CC]),
      maplist(valid_word, [AC, BC, CC]),
      append([AC, BC, CC], All), sort(All, Letters), length(Letters, Count), Count =< 6
    -> true
    ; throw(error(domain_error(input, 'three uppercase words, 1..12 letters each, at most six distinct letters'), _))
    ),
    maplist(make_pair, Letters, Pairs),
    findall(Letter, (member(Word, [AC, BC, CC]), leading(Word, Letter)), Leading0),
    sort(Leading0, Leading),
    reverse(AC, AR), reverse(BC, BR), reverse(CC, CR),
    ( once(columns(AR, BR, CR, 0, Pairs, Leading, [], _)) ->
        word_value(AC, Pairs, AV), word_value(BC, Pairs, BV), word_value(CC, Pairs, CV),
        write('mapping: '), print_pairs(Pairs), nl,
        format('sum: ~d + ~d = ~d~n', [AV, BV, CV])
    ; writeln('no solution')
    ).

main :-
    catch(run, Error,
          (message_to_string(Error, Message), format(user_error, 'error: ~w~n', [Message]), halt(2))),
    halt(0).
