package body Laz_Spot.Special_Vlr
  with SPARK_Mode => On
is
   function Get_Item (Buf : Byte_Buffer; Index : Natural) return Item is
      Off : constant Natural := Header_Length + Index * Item_Length;
   begin
      pragma Assert (Index < Item_Count (Buf'Length));
      pragma Assert (Item_Count (Buf'Length) <= Max_Items);
      pragma Assert
        (Item_Count (Buf'Length)
           <= (Buf'Length - Header_Length) / Item_Length);
      pragma Assert (Index <= Item_Count (Buf'Length) - 1);
      pragma Assert
        ((Index + 1) * Item_Length + Header_Length <= Buf'Length);
      return
        (Item_Type    => Get_U16 (Buf, Off),
         Item_Size    => Get_U16 (Buf, Off + 2),
         Item_Version => Get_U16 (Buf, Off + 4));
   end Get_Item;

   function Parse_Params (Buf : Byte_Buffer) return Header_Params is
      P : Header_Params;
   begin
      P.Compressor       := Get_U16 (Buf, 0);
      P.Coder            := Get_U16 (Buf, 2);
      P.Version_Major    := Buf (4);
      P.Version_Minor    := Buf (5);
      P.Version_Revision := Get_U16 (Buf, 6);
      P.Options          := Get_U32 (Buf, 8);
      P.Chunk_Size       := Get_U32 (Buf, 12);
      P.Num_Items        := Get_U16 (Buf, 32);
      return P;
   end Parse_Params;

   procedure Serialize_Params (P : Header_Params; Buf : out Byte_Buffer) is
   begin
      Buf := (Buf'Range => 0);
      Put_U16 (Buf, 0, P.Compressor);
      Put_U16 (Buf, 2, P.Coder);
      Buf (4) := P.Version_Major;
      Buf (5) := P.Version_Minor;
      Put_U16 (Buf, 6, P.Version_Revision);
      Put_U32 (Buf, 8, P.Options);
      pragma Assert (Buf'First <= 12 and then Buf'Last >= 15);
      Put_U32 (Buf, 12, P.Chunk_Size);
      Put_U64 (Buf, 16, 16#FFFF_FFFF_FFFF_FFFF#);
      Put_U64 (Buf, 24, 16#FFFF_FFFF_FFFF_FFFF#);
      Put_U16 (Buf, 32, P.Num_Items);
   end Serialize_Params;

   procedure Serialize_Item
     (T : Item; Buf : in out Byte_Buffer; Off : Natural)
   is
   begin
      Put_U16 (Buf, Off, T.Item_Type);
      Put_U16 (Buf, Off + 2, T.Item_Size);
      Put_U16 (Buf, Off + 4, T.Item_Version);
   end Serialize_Item;

   function Has_No_Special_Evlrs (Buf : Byte_Buffer) return Boolean is
   begin
      return Get_U64 (Buf, 16) = 16#FFFF_FFFF_FFFF_FFFF#
        and Get_U64 (Buf, 24) = 16#FFFF_FFFF_FFFF_FFFF#;
   end Has_No_Special_Evlrs;

   function Check_Seq
     (Buf        : Byte_Buffer;
      Count      : Natural;
      Compressor : Unsigned_16;
      Base       : Type_Seq;
      Byte_Type  : Unsigned_16) return Boolean
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Base'First = 0
       and then Base'Length <= Max_Items
       and then Count <= Item_Count (Buf'Length);
   --  Base types in order, correct sizes and versions, plus an
   --  optional trailing byte-item of the generation's kind.

   function Check_Seq
     (Buf        : Byte_Buffer;
      Count      : Natural;
      Compressor : Unsigned_16;
      Base       : Type_Seq;
      Byte_Type  : Unsigned_16) return Boolean
   is
      Full : Boolean;
   begin
      if Count < Base'Length or else Count > Base'Length + 1 then
         return False;
      end if;
      Full := Count = Base'Length + 1;
      for I in Base'Range loop
         pragma Loop_Invariant (I >= Base'First);
         declare
            T : constant Item := Get_Item (Buf, I);
         begin
            if T.Item_Type /= Base (I)
              or else not Item_Size_Ok (T)
              or else T.Item_Version
                /= Expected_Item_Version (T.Item_Type, Compressor)
            then
               return False;
            end if;
         end;
      end loop;
      if Full then
         declare
            T : constant Item := Get_Item (Buf, Base'Length);
         begin
            if T.Item_Type /= Byte_Type
              or else not Item_Size_Ok (T)
              or else T.Item_Version
                /= Expected_Item_Version (T.Item_Type, Compressor)
            then
               return False;
            end if;
         end;
      end if;
      return True;
   end Check_Seq;

   function Valid_Combination
     (Buf : Byte_Buffer; Format : Unsigned_8; Compressor : Unsigned_16)
      return Boolean
   is
      Count : constant Natural := Item_Count (Buf'Length);
   begin
      case Format is
         when 0 =>
            return Check_Seq (Buf, Count, Compressor, [0 => 6], 0);
         when 1 =>
            return Check_Seq (Buf, Count, Compressor, [6, 7], 0);
         when 2 =>
            return Check_Seq (Buf, Count, Compressor, [6, 8], 0);
         when 3 =>
            return Check_Seq (Buf, Count, Compressor, [6, 7, 8], 0);
         when 4 =>
            return Check_Seq (Buf, Count, Compressor, [6, 7, 9], 0);
         when 5 =>
            return Check_Seq (Buf, Count, Compressor, [6, 7, 8, 9], 0);
         when 6 =>
            return Check_Seq (Buf, Count, Compressor, [0 => 10], 14);
         when 7 =>
            return Check_Seq (Buf, Count, Compressor, [10, 11], 14);
         when 8 =>
            return Check_Seq (Buf, Count, Compressor, [10, 12], 14);
         when 9 =>
            return Check_Seq (Buf, Count, Compressor, [10, 13], 14);
         when 10 =>
            return Check_Seq (Buf, Count, Compressor, [10, 12, 13], 14);
         when others =>
            return False;
      end case;
   end Valid_Combination;

   function Described_Length (Buf : Byte_Buffer) return Natural is
      Total : Natural := 0;
      Count : constant Natural := Item_Count (Buf'Length);
   begin
      for I in 1 .. Count loop
         pragma Loop_Invariant (Count = Item_Count (Buf'Length));
         pragma Loop_Invariant (I <= Max_Items);
         pragma Loop_Invariant (Total <= (I - 1) * 65_535);
         Total := Total + Natural (Get_Item (Buf, I - 1).Item_Size);
      end loop;
      return Total;
   end Described_Length;

end Laz_Spot.Special_Vlr;
