with Ada.Unchecked_Conversion;

package body Laz_Spot.Gpstime
  with SPARK_Mode => On
is

   function To_U64 is new Ada.Unchecked_Conversion
     (IEEE_Float_64, Unsigned_64);
   function From_U64 is new Ada.Unchecked_Conversion
     (Unsigned_64, IEEE_Float_64);
   pragma Annotate
     (GNATprove, Intentional,
      "type is unsuitable as a target for unchecked conversion",
      "IEEE bit patterns include invalid values; documented trust boundary");
   function To_I32 is new Ada.Unchecked_Conversion
     (Unsigned_32, Integer_32);
   function To_U32 is new Ada.Unchecked_Conversion
     (Integer_32, Unsigned_32);
   function To_I64 is new Ada.Unchecked_Conversion
     (Unsigned_64, Integer_64);
   function To_U64_From_I64 is new Ada.Unchecked_Conversion
     (Integer_64, Unsigned_64);

   --  Sign-extended 32-bit difference added to a 64-bit pattern.
   function Add_Diff (Prev : Unsigned_64; D : Integer_32)
     return Unsigned_64
   is
     (Prev + To_U64_From_I64 (Integer_64 (D)));

   --  Low 32 bits of a 64-bit product, as a signed pattern.
   function Wrap32 (V : Integer_64) return Integer_32 is
     (To_I32 (Unsigned_32 (V mod 2 ** 32)));

   function Next_Frame (F : Frame_Index) return Frame_Index is
     ((F + 1) mod 4);

   function Succ_Frame (F : Frame_Index; Steps : Natural) return Frame_Index is
     ((F + Steps) mod 4)
     with Pre => Steps <= 3,
          Post => Succ_Frame'Result <= 3;

   procedure Init_Context (C : out Gpstime_Context; First : IEEE_Float_64) is
   begin
      Init_Symbols (C.Case_C, 516);
      Init_Symbols (C.D0_C, 6);
      Init_Bank (C.Low_Bank);
      for I in Low_Instance loop
         Init_Instance (C.Low_I (I), 32);
      end loop;
      C.Deltas := [others => 0];
      C.Counter := [others => 0];
      C.Prev := [others => 0];
      C.Prev (0) := To_U64 (First);
      C.Frame := 0;
   end Init_Context;

   --  Wire difference d with sext(d) = D_Pat - sext(Base) mod
   --  2**64, for a 32-bit integer base given as a pattern. Fails
   --  cleanly when the gap is not a 32-bit sign-extension.
   procedure Wire_Diff
     (D_Pat : Unsigned_64; Base : Integer_32;
      D : out Integer_32; Ok : in out Boolean)
   is
      Diff : constant Unsigned_64 :=
        D_Pat - To_U64_From_I64 (Integer_64 (Base));
   begin
      D := 0;
      if not Ok then
         return;
      end if;
      if Diff < 2 ** 31 then
         D := To_I32 (Unsigned_32 (Diff));
      elsif Diff >= Unsigned_64'Last - 2 ** 31 + 1 then
         D :=
           To_I32
             (Unsigned_32 (Diff - (Unsigned_64'Last - 2 ** 32 + 1)));
      else
         Ok := False;
      end if;
   end Wire_Diff;

   --  Shared tail: store the computed pattern and (for value cases)
   --  make it the frame's previous time.
   procedure Finish_Value
     (C : in out Gpstime_Context; Bits : Unsigned_64;
      G : out IEEE_Float_64)
   is
   begin
      C.Prev (C.Frame) := Bits;
      G := From_U64 (Bits);
   end Finish_Value;

   procedure Bump_Counter
     (C : in out Gpstime_Context; Base : Integer_32; D : Integer_32)
   is
   begin
      if C.Counter (C.Frame) >= 3 then
         C.Deltas (C.Frame) := ISum32 (Base, D);
         C.Counter (C.Frame) := 0;
      else
         C.Counter (C.Frame) := C.Counter (C.Frame) + 1;
      end if;
   end Bump_Counter;

   procedure Decode_Value_Case
     (C : in out Gpstime_Context; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      Zero_Kind : Boolean; V : Natural;
      G : out IEEE_Float_64; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
   is
      D      : Integer_32 := 0;
      K_Drop : Natural := 0;
      Dd     : Integer_32 := 0;
      Extra  : Unsigned_64 := 0;
      High   : Unsigned_32 := 0;
      Mult   : Integer_64 := 0;
   begin
      G := From_U64 (C.Prev (C.Frame));
      if Zero_Kind then
         case V is
            when 0 =>
               G := From_U64 (C.Prev (C.Frame));
            when 1 =>
               Decode_Diff
                 (C.Low_Bank, C.Low_I (0), S, Buf, Pos, D, K_Drop,
                  Ok);
               if not Ok then
                  return;
               end if;
               Dd := ISum32 (0, D);
               C.Deltas (C.Frame) := Dd;
               C.Counter (C.Frame) := 0;
               Finish_Value
                 (C, Add_Diff (C.Prev (C.Frame), Dd), G);
            when 2 =>
               Decode_Diff
                 (C.Low_Bank, C.Low_I (8), S, Buf, Pos, D, K_Drop,
                  Ok);
               if not Ok then
                  return;
               end if;
               Read_Bits (S, Buf, Pos, 32, Extra, Ok);
               if not Ok then
                  return;
               end if;
               High :=
                 Unsigned_32
                   (Shift_Right (C.Prev (C.Frame), 32));
               C.Frame := Next_Frame (C.Frame);
               Finish_Value
                 (C,
                  Shift_Left
                      (Unsigned_64 (To_U32 (ISum32 (To_I32 (High), D))),
                     32)
                  or Extra,
                  G);
               C.Deltas (C.Frame) := 0;
               C.Counter (C.Frame) := 0;
            when others =>
               Ok := False;
         end case;
      else
         case V is
            when 511 =>
               G := From_U64 (C.Prev (C.Frame));
            when 0 =>
               Decode_Diff
                 (C.Low_Bank, C.Low_I (7), S, Buf, Pos, D, K_Drop,
                  Ok);
               if not Ok then
                  return;
               end if;
               Dd := ISum32 (0, D);
               Bump_Counter (C, 0, D);
               Finish_Value
                 (C, Add_Diff (C.Prev (C.Frame), Dd), G);
            when 1 =>
               Decode_Diff
                 (C.Low_Bank, C.Low_I (1), S, Buf, Pos, D, K_Drop,
                  Ok);
               if not Ok then
                  return;
               end if;
               C.Counter (C.Frame) := 0;
               Finish_Value
                 (C,
                  Add_Diff
                    (C.Prev (C.Frame),
                     ISum32 (C.Deltas (C.Frame), D)),
                  G);
            when 2 .. 499 =>
               Mult :=
                 Integer_64 (V) * Integer_64 (C.Deltas (C.Frame));
               Decode_Diff
                 (C.Low_Bank,
                  C.Low_I ((if V <= 9 then 2 else 3)), S, Buf, Pos,
                  D, K_Drop, Ok);
               if not Ok then
                  return;
               end if;
               Finish_Value
                 (C,
                  Add_Diff
                    (C.Prev (C.Frame), ISum32 (Wrap32 (Mult), D)),
                  G);
            when 500 =>
               Mult := 500 * Integer_64 (C.Deltas (C.Frame));
               Decode_Diff
                 (C.Low_Bank, C.Low_I (4), S, Buf, Pos, D, K_Drop,
                  Ok);
               if not Ok then
                  return;
               end if;
               Bump_Counter (C, Wrap32 (Mult), D);
               Finish_Value
                 (C,
                  Add_Diff
                    (C.Prev (C.Frame), ISum32 (Wrap32 (Mult), D)),
                  G);
            when 501 .. 509 =>
               Mult :=
                 Integer_64 (500 - V)
                 * Integer_64 (C.Deltas (C.Frame));
               Decode_Diff
                 (C.Low_Bank, C.Low_I (5), S, Buf, Pos, D, K_Drop,
                  Ok);
               if not Ok then
                  return;
               end if;
               Finish_Value
                 (C,
                  Add_Diff
                    (C.Prev (C.Frame), ISum32 (Wrap32 (Mult), D)),
                  G);
            when 510 =>
               Mult := -10 * Integer_64 (C.Deltas (C.Frame));
               Decode_Diff
                 (C.Low_Bank, C.Low_I (6), S, Buf, Pos, D, K_Drop,
                  Ok);
               if not Ok then
                  return;
               end if;
               Bump_Counter (C, Wrap32 (Mult), D);
               Finish_Value
                 (C,
                  Add_Diff
                    (C.Prev (C.Frame), ISum32 (Wrap32 (Mult), D)),
                  G);
            when 512 =>
               Decode_Diff
                 (C.Low_Bank, C.Low_I (8), S, Buf, Pos, D, K_Drop,
                  Ok);
               if not Ok then
                  return;
               end if;
               Read_Bits (S, Buf, Pos, 32, Extra, Ok);
               if not Ok then
                  return;
               end if;
               High :=
                 Unsigned_32
                   (Shift_Right (C.Prev (C.Frame), 32));
               C.Frame := Next_Frame (C.Frame);
               Finish_Value
                 (C,
                  Shift_Left
                      (Unsigned_64 (To_U32 (ISum32 (To_I32 (High), D))),
                     32)
                  or Extra,
                  G);
               C.Deltas (C.Frame) := 0;
               C.Counter (C.Frame) := 0;
            when others =>
               Ok := False;
         end case;
      end if;
   end Decode_Value_Case;

   function Is_Switch (Zero_Kind : Boolean; V : Natural) return Boolean is
     ((Zero_Kind and then V in 3 .. 5)
      or else (not Zero_Kind and then V in 513 .. 515));

   function Switch_Steps (Zero_Kind : Boolean; V : Natural) return Natural is
     (if Zero_Kind then V - 2 else V - 512)
     with Pre => (if Zero_Kind then V in 3 .. 5 else V in 513 .. 515),
          Post => Switch_Steps'Result in 1 .. 3;

   function Is_Full_Store (Zero_Kind : Boolean; V : Natural) return Boolean is
     ((Zero_Kind and then V = 2)
      or else (not Zero_Kind and then V = 512));

   procedure Decode_Next
     (C : in out Gpstime_Context; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      G : out IEEE_Float_64; Ok : in out Boolean)
   is
      E         : Natural := 0;
      Zero_First : Boolean := False;
      E2        : Natural := 0;
      Zero_Next : Boolean := False;
   begin
      G := From_U64 (C.Prev (C.Frame));
      if not Ok then
         return;
      end if;
      Zero_First := C.Deltas (C.Frame) = 0;
      if Zero_First then
         Decode_Symbol (C.D0_C, S, Buf, Pos, E, Ok);
      else
         Decode_Symbol (C.Case_C, S, Buf, Pos, E, Ok);
      end if;
      if not Ok then
         return;
      end if;
      if Is_Switch (Zero_First, E) then
         C.Frame := Succ_Frame (C.Frame, Switch_Steps (Zero_First, E));
         Zero_Next := C.Deltas (C.Frame) = 0;
         if Zero_Next then
            Decode_Symbol (C.D0_C, S, Buf, Pos, E2, Ok);
         else
            Decode_Symbol (C.Case_C, S, Buf, Pos, E2, Ok);
         end if;
         if not Ok then
            return;
         end if;
         if Is_Switch (Zero_Next, E2)
           or else Is_Full_Store (Zero_Next, E2)
         then
            Ok := False;
            return;
         end if;
         Decode_Value_Case
           (C, S, Buf, Pos, Zero_Next, E2, G, Ok);
      else
         --  Single value case (full stores land here too).
         Decode_Value_Case (C, S, Buf, Pos, Zero_First, E, G, Ok);
      end if;
   end Decode_Next;

   procedure Encode_Next
     (C : in out Gpstime_Context; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      G : IEEE_Float_64; Ok : in out Boolean)
   is
      Want     : constant Unsigned_64 := To_U64 (G);
      F        : Frame_Index := C.Frame;
      Use_F    : Frame_Index := C.Frame;
      Found    : Boolean := False;
      V        : Natural := 511;
      Zero_V   : Boolean := False;
      D_Full   : Integer_64 := 0;
      D_Low    : Integer_32 := 0;
      Mult     : Integer_64 := 0;
      K_Drop   : Natural := 0;
      Extra    : Unsigned_64 := 0;
      High_P   : Unsigned_32 := 0;
      High_G   : Unsigned_32 := 0;
   begin
      if not Ok then
         return;
      end if;
      --  Prefer the current frame, then successors in order.
      for Step in 0 .. 3 loop
         F := Succ_Frame (C.Frame, Step);
         D_Full := To_I64 (Want - C.Prev (F));
         if D_Full = 0 then
            Use_F := F;
            V := (if C.Deltas (F) = 0 then 0 else 511);
            Zero_V := C.Deltas (F) = 0;
            Found := True;
            exit;
         elsif C.Deltas (F) /= 0 then
            for M in 1 .. 500 loop
               if D_Full = Integer_64 (M) * Integer_64 (C.Deltas (F))
               then
                  Use_F := F;
                  V := M;
                  Zero_V := False;
                  Found := True;
                  exit;
               end if;
            end loop;
            if Found then
               exit;
            end if;
            for M in 1 .. 10 loop
               if D_Full
                 = (-Integer_64 (M)) * Integer_64 (C.Deltas (F))
               then
                  Use_F := F;
                  V := (if M < 10 then 500 + M else 510);
                  Zero_V := False;
                  Found := True;
                  exit;
               end if;
            end loop;
            if Found then
               exit;
            end if;
            if D_Full >= Integer_64 (Integer_32'First)
              and then D_Full <= Integer_64 (Integer_32'Last)
            then
               Use_F := F;
               V := 0;
               Zero_V := False;
               Found := True;
               exit;
            end if;
         elsif D_Full >= Integer_64 (Integer_32'First)
           and then D_Full <= Integer_64 (Integer_32'Last)
         then
            Use_F := F;
            V := 1;
            Zero_V := True;
            Found := True;
            exit;
         end if;
      end loop;
      if not Found then
         --  Full store on the current frame (always first-entry
         --  legal; switches to the next frame).
         Use_F := C.Frame;
         V := (if C.Deltas (C.Frame) = 0 then 2 else 512);
         Zero_V := C.Deltas (C.Frame) = 0;
      end if;
      if Use_F /= C.Frame then
         declare
            Steps : constant Natural :=
              (if Use_F > C.Frame then Use_F - C.Frame
               else Use_F + 4 - C.Frame);
         begin
            if C.Deltas (C.Frame) = 0 then
               Encode_Symbol (C.D0_C, S, Buf, Pos, 2 + Steps, Ok);
            else
               Encode_Symbol
                 (C.Case_C, S, Buf, Pos, 512 + Steps, Ok);
            end if;
            if not Ok then
               return;
            end if;
            C.Frame := Use_F;
         end;
      end if;
      if Zero_V then
         Encode_Symbol (C.D0_C, S, Buf, Pos, V, Ok);
      else
         Encode_Symbol (C.Case_C, S, Buf, Pos, V, Ok);
      end if;
      if not Ok then
         return;
      end if;
      --  Payload mirrors Decode_Value_Case exactly.
      if (Zero_V and then V = 0)
        or else (not Zero_V and then V = 511)
      then
         null;
      elsif Zero_V and then V = 1 then
         declare
            D64 : constant Integer_64 := To_I64 (Want - C.Prev (C.Frame));
         begin
            if D64 < Integer_64 (Integer_32'First)
              or else D64 > Integer_64 (Integer_32'Last)
            then
               Ok := False;
               return;
            end if;
            D_Low := Integer_32 (D64);
         end;
         Encode_Diff
           (C.Low_Bank, C.Low_I (0), S, Buf, Pos,
            IDiff32 (0, D_Low), K_Drop, Ok);
         if not Ok then
            return;
         end if;
         C.Deltas (C.Frame) := ISum32 (0, D_Low);
         C.Counter (C.Frame) := 0;
         C.Prev (C.Frame) := Want;
      elsif not Zero_V and then V = 0 then
         declare
            D64 : constant Integer_64 := To_I64 (Want - C.Prev (C.Frame));
         begin
            if D64 < Integer_64 (Integer_32'First)
              or else D64 > Integer_64 (Integer_32'Last)
            then
               Ok := False;
               return;
            end if;
            D_Low := Integer_32 (D64);
         end;
         Encode_Diff
           (C.Low_Bank, C.Low_I (7), S, Buf, Pos,
            IDiff32 (0, D_Low), K_Drop, Ok);
         if not Ok then
            return;
         end if;
         Bump_Counter (C, 0, D_Low);
         C.Prev (C.Frame) := Want;
      elsif not Zero_V and then V = 1 then
         Wire_Diff
           (Want - C.Prev (C.Frame), C.Deltas (C.Frame), D_Low, Ok);
         if not Ok then
            return;
         end if;
         Encode_Diff
           (C.Low_Bank, C.Low_I (1), S, Buf, Pos, D_Low, K_Drop,
            Ok);
         if not Ok then
            return;
         end if;
         C.Counter (C.Frame) := 0;
         C.Prev (C.Frame) := Want;
      elsif not Zero_V and then V in 2 .. 500 then
         Mult := Integer_64 (V) * Integer_64 (C.Deltas (C.Frame));
         Wire_Diff
           (Want - C.Prev (C.Frame), Wrap32 (Mult), D_Low, Ok);
         if not Ok then
            return;
         end if;
         Encode_Diff
           (C.Low_Bank,
            C.Low_I ((if V = 500 then 4 elsif V <= 9 then 2 else 3)),
            S, Buf, Pos, D_Low, K_Drop, Ok);
         if not Ok then
            return;
         end if;
         if V = 500 then
            Bump_Counter (C, Wrap32 (Mult), D_Low);
         end if;
         C.Prev (C.Frame) := Want;
      elsif not Zero_V and then V in 501 .. 510 then
         Mult :=
           Integer_64 (500 - V) * Integer_64 (C.Deltas (C.Frame));
         Wire_Diff
           (Want - C.Prev (C.Frame), Wrap32 (Mult), D_Low, Ok);
         if not Ok then
            return;
         end if;
         Encode_Diff
           (C.Low_Bank, C.Low_I ((if V = 510 then 6 else 5)), S,
            Buf, Pos, D_Low, K_Drop, Ok);
         if not Ok then
            return;
         end if;
         if V = 510 then
            Bump_Counter (C, Wrap32 (Mult), D_Low);
         end if;
         C.Prev (C.Frame) := Want;
      else
         --  Full store (V is 2 or 512 by construction here).
         High_P :=
           Unsigned_32 (Shift_Right (C.Prev (C.Frame), 32));
         High_G := Unsigned_32 (Shift_Right (Want, 32));
         Encode_Diff
           (C.Low_Bank, C.Low_I (8), S, Buf, Pos,
            IDiff32 (To_I32 (High_P), To_I32 (High_G)), K_Drop,
            Ok);
         if not Ok then
            return;
         end if;
         Extra := Want and 16#FFFF_FFFF#;
         Write_Bits (S, Buf, Pos, 32, Extra, Ok);
         if not Ok then
            return;
         end if;
         C.Frame := Next_Frame (C.Frame);
         C.Prev (C.Frame) := Want;
         C.Deltas (C.Frame) := 0;
         C.Counter (C.Frame) := 0;
      end if;
   end Encode_Next;

end Laz_Spot.Gpstime;
