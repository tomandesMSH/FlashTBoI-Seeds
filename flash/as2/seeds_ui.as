// ---------------- Seeds: the panel in the menu and the seed during a run ----------------
// F4 in the main menu opens the panel. F4 during a run copies the seed. The seed is shown when a run starts, on the pause
// screen and on the death screen. Device fonts, so the mod needs no pictures.

_global.sdColors = {paper:0x1B1512, line:0x8C7355, text:0xEADCC0, dim:0x9C8B74, good:0x9BD07A, bad:0xE0705A, pick:0x3A2C22};
_global.sdSave = SharedObject.getLocal("tfm_seeds","/");
sdS.wantAll = sdSave.data.all == true;

_global.sdText = function(clip, name, depth, x, y, w, h, size, color, align)
{
   clip.createTextField(name,depth,x,y,w,h);
   var t = clip[name];
   var f = new TextFormat("Courier New",size,color,true);
   f.align = align == undefined ? "left" : align;
   t.setNewTextFormat(f);
   t.selectable = false;
   return t;
};

_global.sdBox = function(clip, x, y, w, h, fill, alpha, line)
{
   if(line != undefined)
   {
      clip.lineStyle(3,line,100);
   }
   clip.beginFill(fill,alpha);
   clip.moveTo(x,y);
   clip.lineTo(x + w,y);
   clip.lineTo(x + w,y + h);
   clip.lineTo(x,y + h);
   clip.lineTo(x,y);
   clip.endFill();
};

// ------------------------------------------------------------------ the panel

_global.sdRowY = [92,144,176,208,240];

_global.sdOpen = function()
{
   var L = _root.sdLayer;
   var men = _root.men.men;
   L.isOpen = true;
   L.closing = false;
   // the state the menu has while its options are open: it doesn't react to keys, nor to its Space button
   L.pos = men.pos;
   men.pos = 4;
   L.row = 0;
   L.note = "";
   L.panel._visible = true;
   L.panel.field.text = sdS.entered == "" ? "" : sdPretty(sdS.entered);
   sdDraw();
};

_global.sdClose = function()
{
   var L = _root.sdLayer;
   L.isOpen = false;
   L.closing = true;
   L.panel._visible = false;
   Selection.setFocus(null);
};

_global.sdNextRun = function()
{
   var S = sdS;
   return S.daily ? "daily run " + sdToday() : (S.entered != "" ? "seed " + sdPretty(S.entered) : "random seed");
};

_global.sdDraw = function()
{
   var L = _root.sdLayer;
   var p = L.panel;
   var last = sdSave.data.last;
   p.row1.text = "Random seed for every run";
   p.row2.text = "Daily run " + sdToday() + " (UTC)";
   p.row3.text = "Random seeds with everything unlocked: " + (sdS.wantAll ? "yes" : "no");
   p.row4.text = last == undefined ? "No run played yet" : "Copy the last seed: " + sdPretty(last);
   p.state.text = "Next run: " + sdNextRun();
   p.note.text = L.note;
   p.note.textColor = L.bad ? sdColors.bad : sdColors.good;
   p.bar._y = sdRowY[L.row] - 4;
   p.bar._visible = L.row > 0;
   if(L.row == 0)
   {
      Selection.setFocus(p.field);
      Selection.setSelection(p.field.text.length,p.field.text.length);
   }
   else
   {
      Selection.setFocus(null);
   }
};

_global.sdNote = function(text, bad)
{
   _root.sdLayer.note = text;
   _root.sdLayer.bad = bad;
   sdDraw();
};

_global.sdChoose = function(row)
{
   var L = _root.sdLayer;
   var S = sdS;
   L.row = row;
   L.bad = false;
   switch(row)
   {
      case 0:
         if(sdClean(L.panel.field.text) == "")
         {
            S.entered = "";
            S.daily = false;
            sdNote("Runs get random seeds.",false);
            return undefined;
         }
         var seed = sdDecode(L.panel.field.text);
         if(seed == undefined)
         {
            sdNote("That isn't a seed. Check the 8 characters.",true);
            return undefined;
         }
         S.entered = seed.code;
         S.daily = false;
         sdClose();
         return undefined;
      case 1:
         S.entered = "";
         S.daily = false;
         L.panel.field.text = "";
         sdClose();
         return undefined;
      case 2:
         S.entered = "";
         S.daily = true;
         L.panel.field.text = "";
         sdClose();
         return undefined;
      case 3:
         S.wantAll = !S.wantAll;
         sdSave.data.all = S.wantAll;
         sdSave.flush();
         sdNote("",false);
         return undefined;
      case 4:
         if(sdSave.data.last != undefined)
         {
            System.setClipboard(sdPretty(sdSave.data.last));
            sdNote("Copied " + sdPretty(sdSave.data.last),false);
         }
   }
};

_global.sdKeyDown = function()
{
   var L = _root.sdLayer;
   var code = Key.getCode();
   if(!L.isOpen)
   {
      if(code == 115 && !L.closing)
      {
         if(_root._currentframe == 5 && _root.men.men.pos != 4 && _root.paus._currentframe == 1)
         {
            sdOpen();
         }
         else if(_root._currentframe == 2 && sdS.code != "")
         {
            System.setClipboard(sdPretty(sdS.code));
            L.copied = 60;
         }
      }
      return undefined;
   }
   if(code == 27 || code == 115)
   {
      sdClose();
   }
   else if(code == 13)
   {
      sdChoose(L.row);
   }
   else if(code == 38 || code == 40)
   {
      L.row = (L.row + (code == 40 ? 1 : 4)) % 5;
      sdDraw();
   }
};

_global.sdMakeUi = function()
{
   _root.createEmptyMovieClip("sdLayer",1048506);
   var L = _root.sdLayer;
   // the seed at the bottom of the screen
   // the game draws 640 x 480 and makes _root bigger to fit its window; the layer has 800 x 600
   L._xscale = L._yscale = 80;
   L.createEmptyMovieClip("tag",1);
   sdBox(L.tag,0,0,300,24,0,70);
   L.tag._x = 250;
   L.tag._y = 574;
   sdText(L.tag,"label",1,0,2,300,22,14,sdColors.text,"center");
   L.tag._visible = false;
   // the panel
   L.createEmptyMovieClip("panel",2);
   var p = L.panel;
   p._x = 130;
   p._y = 120;
   sdBox(p,0,0,540,360,sdColors.paper,96,sdColors.line);
   // clicks don't go through to the menu
   p.onRelease = function()
   {
   };
   p.useHandCursor = false;
   p.createEmptyMovieClip("bar",1);
   sdBox(p.bar,16,0,508,30,sdColors.pick,100);
   sdText(p,"title",2,20,14,500,34,24,sdColors.text).text = "SEEDS";
   sdText(p,"help",3,20,56,500,24,15,sdColors.dim).text = "Type or paste a seed and press Enter:";
   p.createEmptyMovieClip("well",4);
   sdBox(p.well,20,88,500,44,0,100,sdColors.line);
   var f = sdText(p,"field",5,30,92,480,38,28,sdColors.text);
   f.type = "input";
   f.selectable = true;
   f.maxChars = 24;
   f.onChanged = function(t)
   {
      _root.sdLayer.typed = true;
      _root.sdLayer.panel.note.text = "";
   };
   var i = 1;
   while(i < 5)
   {
      sdText(p,"row" + i,10 + i,24,sdRowY[i],496,24,15,sdColors.text);
      i++;
   }
   sdText(p,"state",20,20,298,500,22,15,sdColors.good);
   sdText(p,"note",21,20,276,500,22,14,sdColors.good);
   sdText(p,"keys",22,20,328,500,22,13,sdColors.dim).text = "Up / Down, Enter: choose     Esc: close";
   p._visible = false;
   L.copied = 0;
   L.shown = 0;
   L.onKeyDown = sdKeyDown;
   Key.addListener(L);
   // mouse: over the rows (a clip with onRelease takes the clicks, so the position is what counts)
   L.onMouseDown = function()
   {
      if(this.isOpen)
      {
         var y = this.panel._ymouse;
         var x = this.panel._xmouse;
         var r = 1;
         while(r < 5)
         {
            if(x > 16 && x < 524 && y >= sdRowY[r] - 4 && y < sdRowY[r] + 28)
            {
               sdChoose(r);
               return undefined;
            }
            r++;
         }
      }
   };
   L.onEnterFrame = sdFrame;
};

_global.sdFrame = function()
{
   var at = _root._currentframe;
   var S = sdS;
   // normally done by the floor generator itself (seeds_rng.as)
   if(S.locker != undefined || S.hold != undefined)
   {
      sdFloorDone();
   }
   if(this.isOpen && at != 5)
   {
      sdClose();
   }
   if(this.closing && !Key.sdIsDown(27) && !Key.sdIsDown(13) && !Key.sdIsDown(115))
   {
      this.closing = false;
      var men = _root.men.men;
      if(at == 5 && men.pos == 4)
      {
         men.pos = this.pos;
         men.fire = 18;
      }
   }
   if(this.typed)
   {
      // not in onChanged: the player isn't done with the key there, and Backspace would delete more
      this.typed = false;
      var f = this.panel.field;
      var c = sdClean(f.text).substr(0,8);
      c = c.length > 4 ? sdPretty(c) : c;
      if(f.text != c)
      {
         f.text = c;
         Selection.setSelection(c.length,c.length);
      }
   }
   // in the menu on the right, "Options" is in the middle
   this.tag._x = at == 5 ? 490 : 250;
   var text = "";
   if(at == 5 && !this.isOpen)
   {
      text = "F4: seeds (" + sdNextRun() + ")";
   }
   else if(at == 2 && S.code != "")
   {
      if(this.runs != S.runs)
      {
         this.runs = S.runs;
         this.shown = 150;
         sdSave.data.last = S.code;
      }
      this.shown--;
      this.copied--;
      var page = _root.hud.paus._currentframe;
      if(this.copied > 0)
      {
         text = "Seed copied: " + sdPretty(S.code);
      }
      else if(this.shown > 0 || page == 2 || page == 3)
      {
         text = (S.day != "" ? "Daily " + S.day + "  " : "Seed ") + sdPretty(S.code) + (S.all ? "" : "  (" + _root.tfmSeed.unlocks + ")");
      }
   }
   if(this.text != text)
   {
      this.text = text;
      this.tag.label.text = text;
      this.tag._visible = text != "";
   }
};

sdMakeUi();

// While the panel is open the menu and the other mods get no keys, as with the Debug Console
if(Key.sdIsDown == undefined)
{
   Key.sdIsDown = Key.isDown;
   ASSetPropFlags(Key,"isDown",0,4);
   Key.isDown = function(code)
   {
      return _root.sdLayer.isOpen || _root.sdLayer.closing ? false : Key.sdIsDown(code);
   };
}
// ---------------- end Seeds ----------------
