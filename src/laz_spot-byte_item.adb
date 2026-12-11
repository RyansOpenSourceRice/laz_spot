package body Laz_Spot.Byte_Item
  with SPARK_Mode => On
is
   Empty_Codec : constant Symbol_Codec (Symbols => 256) :=
     (Symbols => 256,
      Counts => [others => 1],
      Dist => [others => 0],
      Update_Cycle => 0,
      Symbols_Until_Update => 0);

   procedure Init_Context (C : out Byte_Context; First : Byte_Buffer) is
   begin
      C.Codecs := [others => Empty_Codec];
      C.Prev := [1 .. C.Count => 0];
      for I in First'Range loop
         Init_Symbols (C.Codecs (I), 256);
         C.Prev (I) := First (I);
      end loop;
   end Init_Context;

   procedure Decode_Next
     (C : in out Byte_Context; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Byte_Buffer; Ok : in out Boolean)
   is
      Sym : Natural := 0;
   begin
      V := C.Prev;
      if not Ok then
         return;
      end if;
      for I in V'Range loop
         Decode_Symbol (C.Codecs (I), S, Buf, Pos, Sym, Ok);
         if not Ok then
            return;
         end if;
         V (I) := C.Prev (I) + Byte (Sym);
         C.Prev (I) := V (I);
      end loop;
   end Decode_Next;

    procedure Encode_Next
      (C : in out Byte_Context; S : in out Stream;
       Buf : in out Byte_Buffer; Pos : in out Natural;
       V : Byte_Buffer; Ok : in out Boolean)
    is
    begin
       if not Ok then
          return;
       end if;
       for I in C.Prev'Range loop
          Encode_Byte (C, I, S, Buf, Pos, V (I), Ok);
          if not Ok then
             return;
          end if;
       end loop;
    end Encode_Next;

    procedure Decode_Byte
      (C : in out Byte_Context; I : Natural; S : in out Stream;
       Buf : Byte_Buffer; Pos : in out Natural;
       V : out Unsigned_8; Ok : in out Boolean)
    is
       Sym : Natural := 0;
    begin
       V := C.Prev (I);
       if not Ok then
          return;
       end if;
       Decode_Symbol (C.Codecs (I), S, Buf, Pos, Sym, Ok);
       if not Ok then
          return;
       end if;
       V := C.Prev (I) + Byte (Sym);
       C.Prev (I) := V;
    end Decode_Byte;

    procedure Encode_Byte
      (C : in out Byte_Context; I : Natural; S : in out Stream;
       Buf : in out Byte_Buffer; Pos : in out Natural;
       V : Unsigned_8; Ok : in out Boolean)
    is
    begin
       if not Ok then
          return;
       end if;
       declare
          Sym : constant Natural := Natural (V - C.Prev (I));
       begin
          pragma Assert (Sym < 256);
          Encode_Symbol (C.Codecs (I), S, Buf, Pos, Sym, Ok);
       end;
       if not Ok then
          return;
       end if;
       C.Prev (I) := V;
    end Encode_Byte;

end Laz_Spot.Byte_Item;
