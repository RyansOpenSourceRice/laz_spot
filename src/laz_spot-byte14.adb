with Interfaces; use Interfaces;

package body Laz_Spot.Byte14
  with SPARK_Mode => On
is

    procedure Init_One
      (C : in out Byte14_Context; Idx : Natural; First : Byte_Buffer)
      with Pre => C.Count > 0
        and then Idx <= 3
        and then First'First = 1
        and then First'Length = C.Count;

    procedure Init_Context
      (C : out Byte14_Context; First : Byte_Buffer;
       Lead_Ctx : Natural := 0)
    is
       N   : constant Natural := C.Count;
       Tmp : Byte14_Context (N);
    begin
       Tmp.First := First;
       Byte_Item.Init_Context (Tmp.Ctx.C0, First);
       Byte_Item.Init_Context (Tmp.Ctx.C1, First);
       Byte_Item.Init_Context (Tmp.Ctx.C2, First);
       Byte_Item.Init_Context (Tmp.Ctx.C3, First);
       Tmp.Used := [others => False];
       Tmp.Used (Lead_Ctx) := True;
       Tmp.Cur := Lead_Ctx;
       C := Tmp;
    end Init_Context;

   function Prev_Of (C : Byte14_Context; Idx : Natural) return Byte_Buffer is
     (case Idx is
         when 0 => C.Ctx.C0.Prev,
         when 1 => C.Ctx.C1.Prev,
         when 2 => C.Ctx.C2.Prev,
         when others => C.Ctx.C3.Prev);

   procedure Set_Prev
     (C : in out Byte14_Context; Idx : Natural; V : Byte_Buffer)
     with Pre => Idx <= 3
       and then V'First = 1
       and then V'Length = C.Count
   is
   begin
      case Idx is
         when 0 =>
            C.Ctx.C0.Prev := V;
         when 1 =>
            C.Ctx.C1.Prev := V;
         when 2 =>
            C.Ctx.C2.Prev := V;
         when others =>
            C.Ctx.C3.Prev := V;
      end case;
   end Set_Prev;

   procedure Init_One
     (C : in out Byte14_Context; Idx : Natural; First : Byte_Buffer)
   is
   begin
      case Idx is
         when 0 =>
            Byte_Item.Init_Context (C.Ctx.C0, First);
         when 1 =>
            Byte_Item.Init_Context (C.Ctx.C1, First);
         when 2 =>
            Byte_Item.Init_Context (C.Ctx.C2, First);
         when others =>
            Byte_Item.Init_Context (C.Ctx.C3, First);
      end case;
      C.Used (Idx) := True;
   end Init_One;

   procedure Decode_One
     (C : in out Byte14_Context; Idx : Natural; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Byte_Buffer; Ok : in out Boolean)
     with Pre => C.Count > 0
       and then Idx <= 3
       and then Buf'First = 0
       and then Buf'Last < Natural'Last
       and then V'First = 1
       and then V'Length = C.Count
   is
   begin
      case Idx is
         when 0 =>
            Byte_Item.Decode_Next (C.Ctx.C0, S, Buf, Pos, V, Ok);
         when 1 =>
            Byte_Item.Decode_Next (C.Ctx.C1, S, Buf, Pos, V, Ok);
         when 2 =>
            Byte_Item.Decode_Next (C.Ctx.C2, S, Buf, Pos, V, Ok);
         when others =>
            Byte_Item.Decode_Next (C.Ctx.C3, S, Buf, Pos, V, Ok);
      end case;
   end Decode_One;

   --  One byte of one context from its own stream.
   procedure Decode_One_Byte
     (C : in out Byte14_Context; Idx : Natural; I : Natural;
      S : in out Stream; Buf : Byte_Buffer; Pos : in out Natural;
      V : out Unsigned_8; Ok : in out Boolean)
     with Pre => C.Count > 0
       and then Idx <= 3
       and then I in 1 .. C.Count
       and then Buf'First = 0
       and then Buf'Last < Natural'Last
   is
   begin
      case Idx is
         when 0 =>
            Byte_Item.Decode_Byte (C.Ctx.C0, I, S, Buf, Pos, V, Ok);
         when 1 =>
            Byte_Item.Decode_Byte (C.Ctx.C1, I, S, Buf, Pos, V, Ok);
         when 2 =>
            Byte_Item.Decode_Byte (C.Ctx.C2, I, S, Buf, Pos, V, Ok);
         when others =>
            Byte_Item.Decode_Byte (C.Ctx.C3, I, S, Buf, Pos, V, Ok);
      end case;
   end Decode_One_Byte;

   procedure Encode_One_Byte
     (C : in out Byte14_Context; Idx : Natural; I : Natural;
      S : in out Stream; Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Unsigned_8; Ok : in out Boolean)
     with Pre => C.Count > 0
       and then Idx <= 3
       and then I in 1 .. C.Count
       and then Buf'First = 0
       and then Buf'Last < Natural'Last
   is
   begin
      case Idx is
         when 0 =>
            Byte_Item.Encode_Byte (C.Ctx.C0, I, S, Buf, Pos, V, Ok);
         when 1 =>
            Byte_Item.Encode_Byte (C.Ctx.C1, I, S, Buf, Pos, V, Ok);
         when 2 =>
            Byte_Item.Encode_Byte (C.Ctx.C2, I, S, Buf, Pos, V, Ok);
         when others =>
            Byte_Item.Encode_Byte (C.Ctx.C3, I, S, Buf, Pos, V, Ok);
      end case;
   end Encode_One_Byte;

   function Layer_Present
     (Bufs : Byte_Buffer; Offs : Offset_Vec; I : Natural) return Boolean
   is
   begin
      if I not in Offs'Range then
         return False;
      end if;
      if I < Offs'Last then
         return Offs (I) < Offs (I + 1);
      end if;
      return Offs (I) <= Bufs'Last;
   end Layer_Present;

   procedure Encode_One
     (C : in out Byte14_Context; Idx : Natural; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Byte_Buffer; Ok : in out Boolean)
     with Pre => C.Count > 0
       and then Idx <= 3
       and then Buf'First = 0
       and then Buf'Last < Natural'Last
       and then V'First = 1
       and then V'Length = C.Count
   is
   begin
      case Idx is
         when 0 =>
            Byte_Item.Encode_Next (C.Ctx.C0, S, Buf, Pos, V, Ok);
         when 1 =>
            Byte_Item.Encode_Next (C.Ctx.C1, S, Buf, Pos, V, Ok);
         when 2 =>
            Byte_Item.Encode_Next (C.Ctx.C2, S, Buf, Pos, V, Ok);
         when others =>
            Byte_Item.Encode_Next (C.Ctx.C3, S, Buf, Pos, V, Ok);
      end case;
   end Encode_One;

   procedure Decode_Next
     (C : in out Byte14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Byte_Buffer; Ok : in out Boolean)
    is
       N : constant Natural := C.Count;
    begin
       V := C.First;
       if not Ok then
          return;
       end if;
       if not C.Used (Pt_Ctx) then
          declare
             Source : constant Byte_Buffer (1 .. N) :=
               (if C.Used (C.Cur) then Prev_Of (C, C.Cur)
                else C.First);
          begin
             Init_One (C, Pt_Ctx, Source);
          end;
          Decode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
       elsif Pt_Ctx /= C.Cur then
           --  R1 12.2: borrow from old context, write result back
           --  to old context, new context keeps its saved item.
           declare
              Saved_Prev : constant Byte_Buffer (1 .. N) :=
                Prev_Of (C, Pt_Ctx);
           begin
              Set_Prev (C, Pt_Ctx, Prev_Of (C, C.Cur));
              Decode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
              if not Ok then
                 return;
              end if;
              Set_Prev (C, C.Cur, V);
              Set_Prev (C, Pt_Ctx, Saved_Prev);
           end;
       else
          Decode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
       end if;
       if Ok then
          C.Cur := Pt_Ctx;
       end if;
    end Decode_Next;

   procedure Encode_Next
     (C : in out Byte14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Byte_Buffer; Ok : in out Boolean)
    is
       N : constant Natural := C.Count;
    begin
       if not Ok then
          return;
       end if;
       if not C.Used (Pt_Ctx) then
          declare
             Source : constant Byte_Buffer (1 .. N) :=
               (if C.Used (C.Cur) then Prev_Of (C, C.Cur)
                else C.First);
          begin
             Init_One (C, Pt_Ctx, Source);
          end;
          Encode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
       elsif Pt_Ctx /= C.Cur then
           declare
              Saved_Prev : constant Byte_Buffer (1 .. N) :=
                Prev_Of (C, Pt_Ctx);
           begin
              Set_Prev (C, Pt_Ctx, Prev_Of (C, C.Cur));
              Encode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
              if not Ok then
                 return;
              end if;
              Set_Prev (C, C.Cur, V);
              Set_Prev (C, Pt_Ctx, Saved_Prev);
           end;
       else
          Encode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
       end if;
       if Ok then
          C.Cur := Pt_Ctx;
       end if;
    end Encode_Next;

   procedure Switch_For_Codec
     (C : in out Byte14_Context; Pt_Ctx : Natural;
      Saved : out Byte_Buffer; Swapped : out Boolean)
     with Pre => C.Count > 0
       and then Pt_Ctx <= 3
       and then Saved'First = 1
       and then Saved'Length = C.Count
   is
      N : constant Natural := C.Count;
   begin
      Swapped := False;
      Saved := C.First;
      if not C.Used (Pt_Ctx) then
         declare
            Source : constant Byte_Buffer (1 .. N) :=
              (if C.Used (C.Cur) then Prev_Of (C, C.Cur)
               else C.First);
         begin
            Init_One (C, Pt_Ctx, Source);
         end;
      elsif Pt_Ctx /= C.Cur then
         Saved := Prev_Of (C, Pt_Ctx);
         Set_Prev (C, Pt_Ctx, Prev_Of (C, C.Cur));
         Swapped := True;
      end if;
   end Switch_For_Codec;

   procedure Decode_Layered
     (C : in out Byte14_Context; Pt_Ctx : Natural;
      Ss : in out Stream_Vec; Bufs : Byte_Buffer; Offs : Offset_Vec;
      Ps : in out Position_Vec; V : out Byte_Buffer; Ok : in out Boolean)
   is
      N       : constant Natural := C.Count;
      Saved   : Byte_Buffer (1 .. N) := [others => 0];
      Swapped : Boolean := False;
       B       : Unsigned_8;
    begin
       V := C.First;
       if not Ok then
          return;
       end if;
       Switch_For_Codec (C, Pt_Ctx, Saved, Swapped);
       for I in 1 .. C.Count loop
          if Layer_Present (Bufs, Offs, I) then
             Decode_One_Byte
               (C, Pt_Ctx, I, Ss (I), Bufs, Ps (I), B, Ok);
             if not Ok then
                return;
             end if;
             V (I) := B;
          end if;
       end loop;
        if Swapped then
           --  R1 12.2: result goes back to the old context only,
           --  new context keeps its saved item.
           Set_Prev (C, C.Cur, V);
           Set_Prev (C, Pt_Ctx, Saved);
        end if;
       if Ok then
          C.Cur := Pt_Ctx;
       end if;
    end Decode_Layered;

   procedure Encode_Layered
     (C : in out Byte14_Context; Pt_Ctx : Natural;
      Ss : in out Stream_Vec; Bufs : in out Byte_Buffer;
      Offs : Offset_Vec; Ps : in out Position_Vec;
      V : Byte_Buffer; Ok : in out Boolean)
   is
      N       : constant Natural := C.Count;
      Saved   : Byte_Buffer (1 .. N) := [others => 0];
      Swapped : Boolean := False;
      pragma Unreferenced (Offs);
   begin
      if not Ok then
         return;
      end if;
      Switch_For_Codec (C, Pt_Ctx, Saved, Swapped);
       for I in 1 .. C.Count loop
          Encode_One_Byte
            (C, Pt_Ctx, I, Ss (I), Bufs, Ps (I), V (I), Ok);
          if not Ok then
             return;
          end if;
       end loop;
        if Swapped then
           --  R1 12.2: result goes back to the old context only,
           --  new context keeps its saved item.
           Set_Prev (C, C.Cur, V);
           Set_Prev (C, Pt_Ctx, Saved);
        end if;
       if Ok then
          C.Cur := Pt_Ctx;
       end if;
    end Encode_Layered;

end Laz_Spot.Byte14;
