with Ada.Unchecked_Conversion;
package body Laz_Spot.Wave13
  with SPARK_Mode => On
is
   function To_I32 is new Ada.Unchecked_Conversion
     (Unsigned_32, Integer_32);
   function To_U32 is new Ada.Unchecked_Conversion
     (Integer_32, Unsigned_32);
   function Bits_32 is new Ada.Unchecked_Conversion
     (IEEE_Float_32, Unsigned_32);
   function From_Bits_32 is new Ada.Unchecked_Conversion
     (Unsigned_32, IEEE_Float_32);
   pragma Annotate
     (GNATprove, Intentional,
      "type is unsuitable as a target for unchecked conversion",
      "IEEE bit patterns include invalid values; documented trust boundary");
   function To_U64_From_I64 is new Ada.Unchecked_Conversion
     (Integer_64, Unsigned_64);

   function Pat32 (V : Unsigned_32) return Integer_32 is
     (To_I32 (V));

   function Pat_Of (V : Integer_32) return Unsigned_32 is
     (To_U32 (V));

   procedure Init_Odt (X : out Odt_Codecs) is
   begin
      X := [others => <>];
      for I in X'Range loop
         Init_Symbols (X (I), 4);
      end loop;
   end Init_Odt;

   procedure Init_Context (C : out Wave13_Context; First : Packet) is
   begin
      Init_Symbols (C.Desc, 256);
      Init_Odt (C.Odt);
      Init_Bank (C.Off_Bank);
      Init_Instance (C.Off_I, 32);
      Init_Bank (C.Size_Bank);
      Init_Instance (C.Size_I, 32);
      Init_Bank (C.Ret_Bank);
      Init_Instance (C.Ret_I, 32);
      Init_Bank (C.Pd_Bank);
      for I in Pd_Instances'Range loop
         Init_Instance (C.Pd_I (I), 32);
      end loop;
      C.Prev := First;
      C.Prev_Odt := 0;
      C.Last_Diff := 0;
   end Init_Context;

   --  Wire difference d with sext(d) = Gap - sext(Base) mod 2**64.
   procedure Wire_Diff
     (Gap : Unsigned_64; Base : Integer_32;
      D : out Integer_32; Ok : in out Boolean)
   is
      Diff : constant Unsigned_64 :=
        Gap - To_U64_From_I64 (Integer_64 (Base));
   begin
      D := 0;
      if not Ok then
         return;
      end if;
      if Diff < 2 ** 31 then
         D := To_I32 (Unsigned_32 (Diff));
      elsif Diff >= Unsigned_64'Last - 2 ** 31 + 1 then
         D :=
           To_I32 (Unsigned_32 (Diff - (Unsigned_64'Last - 2 ** 32 + 1)));
      else
         Ok := False;
      end if;
   end Wire_Diff;

   procedure Decode_Next
     (C : in out Wave13_Context; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      P : out Packet; Ok : in out Boolean)
   is
      Sym   : Natural := 0;
      T     : Natural := 0;
      D     : Integer_32 := 0;
      K_Drop : Natural := 0;
      Full  : Unsigned_64 := 0;
      Diff  : Integer_32 := 0;
   begin
      P := C.Prev;
      if not Ok then
         return;
      end if;
      Decode_Symbol (C.Desc, S, Buf, Pos, Sym, Ok);
      if not Ok then
         return;
      end if;
      P.Descriptor := Unsigned_8 (Sym mod 256);
      Decode_Symbol (C.Odt (C.Prev_Odt), S, Buf, Pos, T, Ok);
      if not Ok then
         return;
      end if;
      case T is
         when 0 =>
            P.Data_Offset := C.Prev.Data_Offset;
         when 1 =>
            P.Data_Offset :=
              C.Prev.Data_Offset
              + Unsigned_64 (C.Prev.Data_Size);
         when 2 =>
            Decode_Diff
              (C.Off_Bank, C.Off_I, S, Buf, Pos, D, K_Drop, Ok);
            if not Ok then
               return;
            end if;
            Diff := ISum32 (C.Last_Diff, D);
            P.Data_Offset :=
              C.Prev.Data_Offset
              + To_U64_From_I64 (Integer_64 (Diff));
            C.Last_Diff := Diff;
         when 3 =>
            Read_Bits (S, Buf, Pos, 64, Full, Ok);
            if not Ok then
               return;
            end if;
            P.Data_Offset := Full;
         when others =>
            Ok := False;
            return;
      end case;
      C.Prev_Odt := T mod 4;
      Decode_Diff
        (C.Size_Bank, C.Size_I, S, Buf, Pos, D, K_Drop, Ok);
      if not Ok then
         return;
      end if;
      P.Data_Size :=
        Pat_Of (ISum32 (Pat32 (C.Prev.Data_Size), D));
      Decode_Diff
        (C.Ret_Bank, C.Ret_I, S, Buf, Pos, D, K_Drop, Ok);
      if not Ok then
         return;
      end if;
      P.Location :=
        From_Bits_32
          (Pat_Of (ISum32 (Pat32 (Bits_32 (C.Prev.Location)), D)));
      Decode_Diff
        (C.Pd_Bank, C.Pd_I (0), S, Buf, Pos, D, K_Drop, Ok);
      if not Ok then
         return;
      end if;
      P.Dx :=
        From_Bits_32 (Pat_Of (ISum32 (Pat32 (Bits_32 (C.Prev.Dx)), D)));
      Decode_Diff
        (C.Pd_Bank, C.Pd_I (1), S, Buf, Pos, D, K_Drop, Ok);
      if not Ok then
         return;
      end if;
      P.Dy :=
        From_Bits_32 (Pat_Of (ISum32 (Pat32 (Bits_32 (C.Prev.Dy)), D)));
      Decode_Diff
        (C.Pd_Bank, C.Pd_I (2), S, Buf, Pos, D, K_Drop, Ok);
      if not Ok then
         return;
      end if;
      P.Dz :=
        From_Bits_32 (Pat_Of (ISum32 (Pat32 (Bits_32 (C.Prev.Dz)), D)));
      C.Prev := P;
    end Decode_Next;

   procedure Encode_Next
     (C : in out Wave13_Context; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      P : Packet; Ok : in out Boolean)
   is
      T      : Natural := 3;
      D      : Integer_32 := 0;
      K_Drop : Natural := 0;
      Gap    : Unsigned_64 := 0;
   begin
      if not Ok then
         return;
      end if;
      Encode_Symbol
        (C.Desc, S, Buf, Pos, Natural (P.Descriptor), Ok);
      if not Ok then
         return;
      end if;
      if P.Data_Offset = C.Prev.Data_Offset then
         T := 0;
      elsif P.Data_Offset
        = C.Prev.Data_Offset + Unsigned_64 (C.Prev.Data_Size)
      then
         T := 1;
      else
         Gap := P.Data_Offset - C.Prev.Data_Offset;
         Wire_Diff (Gap, C.Last_Diff, D, Ok);
         if Ok then
            T := 2;
         else
            Ok := True;
            T := 3;
         end if;
      end if;
      Encode_Symbol (C.Odt (C.Prev_Odt), S, Buf, Pos, T, Ok);
      if not Ok then
         return;
      end if;
      C.Prev_Odt := T mod 4;
      if T = 2 then
         Encode_Diff (C.Off_Bank, C.Off_I, S, Buf, Pos, D, K_Drop,
           Ok);
         if not Ok then
            return;
         end if;
         C.Last_Diff := ISum32 (C.Last_Diff, D);
      elsif T = 3 then
         Write_Bits (S, Buf, Pos, 64, P.Data_Offset, Ok);
         if not Ok then
            return;
         end if;
      end if;
      Encode_Diff
        (C.Size_Bank, C.Size_I, S, Buf, Pos,
         IDiff32
           (Pat32 (C.Prev.Data_Size),
            Pat32 (P.Data_Size)),
         K_Drop, Ok);
      if not Ok then
         return;
      end if;
      Encode_Diff
        (C.Ret_Bank, C.Ret_I, S, Buf, Pos,
         IDiff32
           (Pat32 (Bits_32 (C.Prev.Location)),
            Pat32 (Bits_32 (P.Location))),
         K_Drop, Ok);
      if not Ok then
         return;
      end if;
      Encode_Diff
        (C.Pd_Bank, C.Pd_I (0), S, Buf, Pos,
         IDiff32
           (Pat32 (Bits_32 (C.Prev.Dx)), Pat32 (Bits_32 (P.Dx))),
         K_Drop, Ok);
      if not Ok then
         return;
      end if;
      Encode_Diff
        (C.Pd_Bank, C.Pd_I (1), S, Buf, Pos,
         IDiff32
           (Pat32 (Bits_32 (C.Prev.Dy)), Pat32 (Bits_32 (P.Dy))),
         K_Drop, Ok);
      if not Ok then
         return;
      end if;
      Encode_Diff
        (C.Pd_Bank, C.Pd_I (2), S, Buf, Pos,
         IDiff32
           (Pat32 (Bits_32 (C.Prev.Dz)), Pat32 (Bits_32 (P.Dz))),
         K_Drop, Ok);
      if not Ok then
         return;
      end if;
      C.Prev := P;
   end Encode_Next;

end Laz_Spot.Wave13;
