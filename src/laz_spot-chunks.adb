with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Integers; use Laz_Spot.Integers;

package body Laz_Spot.Chunks
  with SPARK_Mode => On
is

   function LE_U32 (Buf : Byte_Buffer; At_Pos : Natural) return Unsigned_32 is
     (Unsigned_32 (Buf (At_Pos))
      or Shift_Left (Unsigned_32 (Buf (At_Pos + 1)), 8)
      or Shift_Left (Unsigned_32 (Buf (At_Pos + 2)), 16)
      or Shift_Left (Unsigned_32 (Buf (At_Pos + 3)), 24))
     with Pre => At_Pos >= Buf'First
       and then At_Pos <= Natural'Last - 3
       and then At_Pos + 3 <= Buf'Last;

   procedure Decode_Chunk_Table
     (Buf : Byte_Buffer; Table_Pos : Natural;
      Adaptive : Boolean;
      Chunks : out Chunk_Array; Num : out Natural; Ok : in out Boolean)
   is
      Raw_Count : Unsigned_32 := 0;
      N         : Natural := 0;
      Pos       : Natural := 0;
      S         : Stream;
      Bank      : Corrector_Bank;
      By_Count  : Integer_Instance;
      By_Bytes  : Integer_Instance;
      Prev_C    : Integer_32 := 0;
      Prev_B    : Integer_32 := 0;
      Got_C     : Integer_32 := 0;
      Got_B     : Integer_32 := 0;
   begin
      Num := 0;
      for I in Chunks'Range loop
         Chunks (I) := (Count => 0, Bytes => 0);
      end loop;
      if not Ok then
         return;
      end if;
      if Buf'Last < Buf'First
        or else Buf'Last - Buf'First < 7
        or else Table_Pos < Buf'First
        or else Table_Pos > Buf'Last - 7
      then
         Ok := False;
         return;
      end if;
      if LE_U32 (Buf, Table_Pos) /= Chunk_Table_Version then
         Ok := False;
         return;
      end if;
      Raw_Count := LE_U32 (Buf, Table_Pos + 4);
      if Raw_Count > Unsigned_32 (Natural'Last) then
         Ok := False;
         return;
      end if;
      N := Natural (Raw_Count);
      if N > Chunks'Last then
         Ok := False;
         return;
      end if;
      Num := N;
      if N = 0 then
         return;
      end if;
      if Table_Pos > Natural'Last - 8 then
         Ok := False;
         return;
      end if;
      Pos := Table_Pos + 8;
      Decode_Init (S, Buf, Pos, Ok);
      if not Ok then
         return;
      end if;
      Init_Bank (Bank);
      Init_Instance (By_Count, 32);
      Init_Instance (By_Bytes, 32);
      for I in 0 .. N - 1 loop
         pragma Loop_Invariant (I <= N);
         pragma Loop_Invariant (By_Count.Bits = 32);
         pragma Loop_Invariant (By_Bytes.Bits = 32);
         if Adaptive then
            Decode_I32 (Bank, By_Count, S, Buf, Pos, Prev_C, Got_C, Ok);
            if not Ok then
               return;
            end if;
            if Got_C <= 0 then
               Ok := False;
               return;
            end if;
            pragma Assert (Got_C > 0);
            Prev_C := Got_C;
            Chunks (I).Count := Unsigned_32 (Got_C);
         end if;
         Decode_I32 (Bank, By_Bytes, S, Buf, Pos, Prev_B, Got_B, Ok);
         if not Ok then
            return;
         end if;
         if Got_B < 0 then
            Ok := False;
            return;
         end if;
         pragma Assert (Got_B >= 0);
         Prev_B := Got_B;
         Chunks (I).Bytes := Unsigned_32 (Got_B);
      end loop;
   end Decode_Chunk_Table;

   function First_Chunk_Offset
     (Point_Data_Offset : Unsigned_64; Chunked : Boolean)
      return Unsigned_64
   is
   begin
      if Chunked then
         return Point_Data_Offset + 8;
      end if;
      return Point_Data_Offset;
   end First_Chunk_Offset;

   function Chunk_Offset
     (First : Unsigned_64; Chunks : Chunk_Array; Index : Natural)
      return Unsigned_64
   is
      Off : Unsigned_64 := First;
   begin
      if Index > 0 then
         for I in 0 .. Index - 1 loop
            Off := Off
              + Unsigned_64 (Chunks (I).Bytes);
         end loop;
      end if;
      return Off;
   end Chunk_Offset;

end Laz_Spot.Chunks;
