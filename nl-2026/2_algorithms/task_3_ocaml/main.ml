let fail message = failwith message

let read_input () =
  let buffer = Buffer.create 256 in
  (try while true do Buffer.add_string buffer (input_line stdin); Buffer.add_char buffer ' ' done
   with End_of_file -> ());
  Buffer.contents buffer

let solve input =
  let normalized = String.map (function '\t' | '\r' | '\n' -> ' ' | c -> c) input in
  let tokens = String.split_on_char ' ' normalized |> List.filter (fun s -> s <> "") in
  let numbers = Array.of_list (List.map int_of_string tokens) in
  let position = ref 0 in
  let next () =
    if !position >= Array.length numbers then fail "not enough input values";
    let value = numbers.(!position) in incr position; value
  in
  let n = next () in
  if n < 1 || n > 10 then fail "number of states must be 1..10";
  let valid_state state =
    if state < 0 || state >= n then fail "state number is outside 0..n-1";
    state
  in
  let start = valid_state (next ()) in
  let count = next () in
  if count < 0 || count > n then fail "invalid number of accepting states";
  let accepting = Array.make n false in
  for _ = 1 to count do
    let state = valid_state (next ()) in
    if accepting.(state) then fail "duplicate accepting state";
    accepting.(state) <- true
  done;
  let transitions = Array.init n (fun _ -> Array.init 2 (fun _ -> valid_state (next ()))) in
  if !position <> Array.length numbers then fail "unexpected values after the transition table";
  let reachable = Array.make n false in
  let rec visit state =
    if not reachable.(state) then begin
      reachable.(state) <- true;
      visit transitions.(state).(0);
      visit transitions.(state).(1)
    end
  in
  visit start;
  if Array.exists (fun value -> not value) reachable then fail "all states must be reachable";
  let different = Array.make_matrix n n false in
  let marked a b = different.(min a b).(max a b) in
  for a = 0 to n - 1 do
    for b = a + 1 to n - 1 do
      different.(a).(b) <- accepting.(a) <> accepting.(b)
    done
  done;
  let changed = ref true in
  while !changed do
    changed := false;
    for a = 0 to n - 1 do
      for b = a + 1 to n - 1 do
        if not different.(a).(b) then
          for symbol = 0 to 1 do
            if marked transitions.(a).(symbol) transitions.(b).(symbol) then begin
              different.(a).(b) <- true;
              changed := true
            end
          done
      done
    done
  done;
  let group_of = Array.make n (-1) in
  let groups = ref [] in
  let group_count = ref 0 in
  for state = 0 to n - 1 do
    if group_of.(state) = -1 then begin
      let members = ref [] in
      for other = state to n - 1 do
        if group_of.(other) = -1 && not (marked state other) then begin
          group_of.(other) <- !group_count;
          members := other :: !members
        end
      done;
      groups := List.rev !members :: !groups;
      incr group_count
    end
  done;
  let groups = Array.of_list (List.rev !groups) in
  let list_text items = String.concat " " (List.map string_of_int items) in
  Printf.printf "groups=%d\n" !group_count;
  Array.iteri (fun index members -> Printf.printf "%d: %s\n" index (list_text members)) groups;
  Printf.printf "start=%d\n" group_of.(start);
  let final_groups = ref [] in
  Array.iteri (fun index members ->
      if accepting.(List.hd members) then final_groups := index :: !final_groups) groups;
  Printf.printf "accepting=%s\n"
    (if !final_groups = [] then "none" else list_text (List.rev !final_groups));
  print_endline "transitions:";
  Array.iteri (fun index members ->
      let state = List.hd members in
      Printf.printf "%d %d %d\n" index
        group_of.(transitions.(state).(0)) group_of.(transitions.(state).(1))) groups

let () =
  try solve (read_input ()) with
  | Failure message -> prerr_endline ("error: " ^ message); exit 2
  | Invalid_argument message -> prerr_endline ("error: " ^ message); exit 2
