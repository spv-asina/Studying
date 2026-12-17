with Ada.Text_IO;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Command_Line;
with Ada.Exceptions;

procedure Main is
   use Ada.Text_IO;
   use Ada.Strings;
   use Ada.Strings.Fixed;

   subtype Codeword is String (1 .. 7);
   subtype Payload is String (1 .. 4);
   type Decoded is record
      Position : Natural range 0 .. 7 := 0;
      Corrected : Codeword := (others => '0');
      Data : Payload := (others => '0');
   end record;

   function Image (Value : Integer) return String is
     (Trim (Integer'Image (Value), Both));

   function Decode (Word : Codeword) return Decoded is
      Result : Decoded;
      Parity : Natural;
      Check_Position : Positive;
   begin
      Result.Corrected := Word;
      for Power in 0 .. 2 loop
         Check_Position := 2 ** Power;
         Parity := 0;
         for I in 1 .. 7 loop
            if (I / Check_Position) mod 2 = 1 and then Word (I) = '1' then
               Parity := (Parity + 1) mod 2;
            end if;
         end loop;
         if Parity = 1 then
            Result.Position := Result.Position + Check_Position;
         end if;
      end loop;
      if Result.Position /= 0 then
         if Result.Corrected (Result.Position) = '0' then
            Result.Corrected (Result.Position) := '1';
         else
            Result.Corrected (Result.Position) := '0';
         end if;
      end if;
      Result.Data := Result.Corrected (3) & Result.Corrected (5)
        & Result.Corrected (6) & Result.Corrected (7);
      return Result;
   end Decode;

   Count : Integer;
begin
   Count := Integer'Value (Trim (Get_Line, Both));
   if Count not in 1 .. 64 then
      raise Constraint_Error with "word count must be 1..64";
   end if;
   declare
      Words : array (1 .. Count) of Codeword;
      Results : array (1 .. Count) of Decoded;
      Completed : array (1 .. Count) of Boolean := (others => False);
   begin
      for I in Words'Range loop
         declare
            Line : constant String := Trim (Get_Line, Both);
         begin
            if Line'Length /= 7 then
               raise Constraint_Error with "every codeword must have seven bits";
            end if;
            for C of Line loop
               if C /= '0' and then C /= '1' then
                  raise Constraint_Error with "codewords may contain only 0 and 1";
               end if;
            end loop;
            Words (I) := Line;
         end;
      end loop;
      while not End_Of_File loop
         if Trim (Get_Line, Both)'Length /= 0 then
            raise Constraint_Error with "unexpected data after codewords";
         end if;
      end loop;
      declare
         task type Worker is
            entry Start (Index : Positive);
         end Worker;
         task body Worker is
            Id : Positive;
         begin
            accept Start (Index : Positive) do
               Id := Index;
            end Start;
            Results (Id) := Decode (Words (Id));
            Completed (Id) := True;
         end Worker;
         Workers : array (1 .. Count) of Worker;
      begin
         for I in Workers'Range loop
            Workers (I).Start (I);
         end loop;
      end;
      for I in Completed'Range loop
         if not Completed (I) then
            raise Program_Error with "a worker did not finish";
         end if;
      end loop;
      Put_Line ("tasks=" & Image (Count));
      for I in Words'Range loop
         Put_Line (Image (I) & " received=" & Words (I)
           & " error=" & Image (Results (I).Position)
           & " corrected=" & Results (I).Corrected
           & " data=" & Results (I).Data);
      end loop;
   end;
exception
   when Error : others =>
      Put_Line (Standard_Error, "error: " & Ada.Exceptions.Exception_Message (Error));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Main;
