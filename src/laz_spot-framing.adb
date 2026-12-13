package body Laz_Spot.Framing
  with SPARK_Mode => On
is

   function Has_Point14 (Vlr : Byte_Buffer) return Boolean
     with Pre => Vlr'First = 0
       and then Vlr'Last < Natural'Last
       and then Payload_Complete (Vlr'Length)
   is
      Found : Boolean := False;
   begin
      if Item_Count (Vlr'Length) = 0 then
         return False;
      end if;
      for I in 0 .. Item_Count (Vlr'Length) - 1 loop
         if Get_Item (Vlr, I).Item_Type = Point14_Item then
            Found := True;
         end if;
      end loop;
      return Found;
   end Has_Point14;

   function Layer_Entry_Count (Vlr : Byte_Buffer) return Natural is
      Need : Natural := 0;
   begin
      if not Has_Point14 (Vlr) then
         return 0;
      end if;
      Need := 1 + Point14_Layers;
      for I in 0 .. Item_Count (Vlr'Length) - 1 loop
         declare
            T : constant Item := Get_Item (Vlr, I);
         begin
            if T.Item_Type = RGB14_Item then
               if Need = Natural'Last then
                  return 0;
               end if;
               Need := Need + 1;
            elsif T.Item_Type = RGBNIR14_Item then
               if Need > Natural'Last - 2 then
                  return 0;
               end if;
               Need := Need + 2;
            elsif T.Item_Type = Wavepacket14_Item then
               if Need = Natural'Last then
                  return 0;
               end if;
               Need := Need + 1;
            elsif T.Item_Type = Byte14_Item then
               if Natural (T.Item_Size) > Natural'Last - Need then
                  return 0;
               end if;
               Need := Need + Natural (T.Item_Size);
            end if;
         end;
      end loop;
      return Need;
   end Layer_Entry_Count;

   function Item_Offset (Vlr : Byte_Buffer; Index : Natural) return Natural is
      Off : Natural := 0;
   begin
      if Index > 0 then
         for I in 0 .. Index - 1 loop
            declare
               Size : constant Natural :=
                 Natural (Get_Item (Vlr, I).Item_Size);
            begin
               if Size > Natural'Last - Off then
                  return Natural'Last;
               end if;
               Off := Off + Size;
            end;
         end loop;
      end if;
      return Off;
   end Item_Offset;

   function LE_U32 (Buf : Byte_Buffer; At_Pos : Natural) return Unsigned_32 is
     (Unsigned_32 (Buf (At_Pos))
      or Shift_Left (Unsigned_32 (Buf (At_Pos + 1)), 8)
      or Shift_Left (Unsigned_32 (Buf (At_Pos + 2)), 16)
      or Shift_Left (Unsigned_32 (Buf (At_Pos + 3)), 24))
     with Pre => At_Pos >= Buf'First
       and then At_Pos <= Natural'Last - 3
       and then At_Pos + 3 <= Buf'Last;

   procedure Decode_Layer_Table
     (Vlr : Byte_Buffer; Buf : Byte_Buffer; Layer_Pos : Natural;
      Sizes : out Layer_Array; Num : out Natural;
      Chunk_Size : out Unsigned_32; Data_Start : out Natural;
      Ok : in out Boolean)
   is
      Need : Natural := 0;
   begin
      Num := 0;
      Chunk_Size := 0;
      Data_Start := 0;
      for I in Sizes'Range loop
         Sizes (I) := 0;
      end loop;
      if not Ok then
         return;
      end if;
      Need := Layer_Entry_Count (Vlr);
      if Need = 0 then
         Ok := False;
         return;
      end if;
      if Need > Natural'Last / 4 then
         --  Pathological item list (far beyond one Byte14 item);
         --  refuse instead of overflowing the table footprint.
         Ok := False;
         return;
      end if;
      if Need - 1 > Sizes'Last then
         Ok := False;
         return;
      end if;
      if 4 * Need - 1 > Buf'Last - Buf'First
        or else Layer_Pos < Buf'First
        or else Layer_Pos > Buf'Last - (4 * Need - 1)
      then
         Ok := False;
         return;
      end if;
      for I in 0 .. Need - 1 loop
         pragma Loop_Invariant (I <= Need);
         pragma Loop_Invariant (Layer_Pos + 4 * I <= Buf'Last - 3);
         Sizes (I) := LE_U32 (Buf, Layer_Pos + 4 * I);
      end loop;
      Num := Need;
      Chunk_Size := Sizes (0);
      if Chunk_Size = 0 then
         Ok := False;
         return;
      end if;
      if Need > (Natural'Last - Layer_Pos) / 4 then
         Ok := False;
         return;
      end if;
      Data_Start := Layer_Pos + 4 * Need;
   end Decode_Layer_Table;

   function Layer_Offset
     (Sizes : Layer_Array; Index : Natural; Data_Start : Natural)
      return Natural
   is
      Off : Natural := Data_Start;
   begin
      if Index > 1 then
         for I in 1 .. Index - 1 loop
            if Sizes (I) > Unsigned_32 (Natural'Last) then
               return Natural'Last;
            end if;
            declare
               Size : constant Natural := Natural (Sizes (I));
            begin
               if Size > Natural'Last - Off then
                  return Natural'Last;
               end if;
               Off := Off + Size;
            end;
         end loop;
      end if;
      return Off;
   end Layer_Offset;

end Laz_Spot.Framing;
