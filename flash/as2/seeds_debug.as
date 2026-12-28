// ---------------- Seeds: TEST-ONLY script (built only with build.py --debug) ----------------
// Plays the same seed several times by itself: every room of the first floors, in another order each time, killing
// everything after another time. What it finds goes to the SharedObjects "tfm_sdtest<digits>"; tools/test/compare.py compares the
// runs. It changes the save (so): tools/test/run.ps1 backs it up and puts it back.
// One player plays one run: run.ps1 starts a copy of the SWF for each, whose name ends with
// three digits: the first floor whose rooms are visited, the last one, and the number of the run.
_root.sdtPart = _root._url.charCodeAt(_root._url.length - 5) - 48;
// 5: only goes to the menu, 6: only starts a run (for screenshots and for trying the keys)
_root.sdtShow = _root.sdtPart == 5 || _root.sdtPart == 6;
_root.sdtSo = SharedObject.getLocal("tfm_sdtest" + _root._url.substr(-7,3),"/");
_root.sdtSo.clear();
_root.sdtSo.data.log = "";
_root.sdtFloors = _root._url.charCodeAt(_root._url.length - 6) - 48;
_root.sdtFrom = _root._url.charCodeAt(_root._url.length - 7) - 48;
// seed, character, order, everything unlocked, hard mode
_root.sdtRuns = [["SDTESTAA",0,"up",false,false],["SDTESTAA",0,"down",false,false],["SDTESTAA",0,"mixed",false,false],["SDTESTBB",0,"up",true,false],["SDTESTAA",1,"up",true,false]];
_root.sdtRuns[7] = ["SDTESTHH",5,"up",true,true];
_root.sdtRuns[8] = ["SDTESTHH",5,"down",true,true];
_root.sdtRuns[9] = ["SDTESTHH",5,"mixed",true,true];
// Flash sees keys that are pressed in other windows too: somebody's Space would use the D6. Only keys sent to this
// window count (tools/test/post.ps1).
_root.sdtKeys = [];
_root.sdtKeyboard = {};
_root.sdtKeyboard.onKeyDown = function()
{
   _root.sdtKeys[Key.getCode()] = true;
};
_root.sdtKeyboard.onKeyUp = function()
{
   _root.sdtKeys[Key.getCode()] = false;
};
Key.addListener(_root.sdtKeyboard);
Key.sdIsDown = function(code)
{
   return _root.sdtKeys[code] == true;
};
_root.so.data.full = false;
_root.eidApplyDisplay();
if(!_root.sdtShow)
{
   _quality = "LOW";
}

_global.sdtLog = function(s)
{
   _root.sdtSo.data.log += s + "\n";
};

// a valid code from 6 fixed characters
_global.sdtCode = function(s, all)
{
   var h = sdMix(sdMix(5,s.charCodeAt(6)),s.charCodeAt(7));
   return sdEncode(h >>> 16,h & 65535,all);
};

// drops: only what lies there, not the enemies (some split or call others)
_global.sdtThings = function(g, drops)
{
   var out = [];
   var i = 0;
   while(i < g.ball.length)
   {
      var e = g.ball[i];
      if(e != g.player && e.s != undefined && e._parent != undefined)
      {
         if(e.s == 5)
         {
            // without where it is (pickups bounce) and how far its animation is
            out.push("p" + e.d._currentframe + ":" + (e.d._currentframe == 10 || e.d._currentframe == 15 ? e.it + "/" : "") + e.col);
         }
         else if(e.s > 5 && !drops)
         {
            out.push("e" + e.s + ":" + e.alter + ":" + e.specol + ":" + e.specoz + ":" + (e.special ? 1 : 0));
         }
      }
      i++;
   }
   out.sort();
   return out.join(" ");
};

_global.sdtKill = function(g)
{
   var i = g.ball.length - 1;
   var left = 0;
   while(i >= 0)
   {
      var m = g.ball[i];
      if(m.s >= 10 && m.s != 33 && m.s != 17 && m.hp > 0 && m != g.player)
      {
         g.hurt(m,m.hp + 100);
         left++;
      }
      i--;
   }
   return left;
};

_global.sdtRooms = function(order)
{
   var rooms = [];
   var e = 0;
   while(e < 170)
   {
      var z = _root.levz[e];
      if(z != undefined && z != 0 && e != 35 && e != 169 && (e != 166 || _root.chaps > 1))
      {
         rooms.push(e);
      }
      e++;
   }
   if(order == "down")
   {
      rooms.reverse();
   }
   else if(order == "mixed")
   {
      var i = rooms.length - 1;
      while(i > 0)
      {
         var j = random(i + 1);
         var t = rooms[i];
         rooms[i] = rooms[j];
         rooms[j] = t;
         i--;
      }
   }
   return rooms;
};

_root.createEmptyMovieClip("sdtLayer",1048504);
_root.sdtLayer.step = 0;
_root.sdtLayer.run = _root.sdtPart;
_root.sdtLayer.n = 0;
_root.sdtLayer.passed = {};
_root.sdtLayer.next = function(step)
{
   this.step = step;
   this.n = 0;
};
_root.sdtLayer.onEnterFrame = function()
{
   var g = _root.a;
   var at = _root._currentframe;
   var ready = at == 2 && g.player != undefined && g.onEnterFrame != undefined;
   var cfg = _root.sdtRuns[this.run];
   this.n++;
   if(_root.sdtShow)
   {
      if(this.n % 60 == 0)
      {
         var L = _root.sdLayer;
         _root.sdtSo.data.log = "UI " + L + " frame " + typeof L.onEnterFrame + " tag " + L.tag + " " + L.tag._visible + " label " + L.tag.label + " text " + L.text + " runs " + L.runs + "/" + sdS.runs + " open " + L.isOpen + " code " + sdS.code + " at " + at + " pos " + _root.men.men.pos + " panel " + L.panel._visible + " field " + L.panel.field.text + " note " + L.note;
         _root.sdtSo.flush();
      }
      if(this.step == 0 && at >= 6 && at <= 8)
      {
         _root.gotoAndStop("menu");
      }
      if(this.step == 0 && at == 5 && _root.sdtPart == 6 && this.n > 60)
      {
         sdS.entered = sdtCode("SDTESTAA",false);
         _root.men.men.cha.skiner = _root.skiner = 0;
         _root.chala = undefined;
         _root.darky(150);
         this.step = 1;
      }
      return undefined;
   }
   _quality = "LOW";
   if(ready)
   {
      g.player.hp = Math.max(6,g.player.mhp);
      g.playsave = 50;
      // drawing is what takes the time
      if(!_root.sdtShow)
      {
         g._visible = _root.hud._visible = false;
      }
   }
   if(ready && this.step == 4 && _root.lev != this.room)
   {
      // the player went through an open door: that room can't be compared any more
      this.passed[this.chaps + "/" + _root.lev] = true;
   }
   switch(this.step)
   {
      case 0:
         if(at == 6 || at == 7 || at == 8)
         {
            _root.gotoAndStop("menu");
         }
         if(at == 5 && this.n > 60)
         {
            sdS.entered = sdtCode(cfg[0],cfg[3]);
            _root.hardmode = cfg[4];
            // the character screen has its own numbers: Eve is 4 there
            _root.men.men.cha.skiner = cfg[1] == 5 ? 4 : cfg[1];
            _root.skiner = cfg[1];
            _root.chala = undefined;
            _root.darky(150);
            this.next(1);
         }
         break;
      case 1:
         // a floor begins
         if(ready && g.fra >= 25 && _root.levz != undefined)
         {
            if(this.chaps == undefined)
            {
               sdtLog("RUN " + this.run + " " + cfg[2] + " " + sdS.code + " character " + _root.skiner + (_root.hardmode ? " hard" : "") + " unlocks " + _root.tfmSeed.unlocks + " t=" + getTimer());
               var plan = [];
               for(var k in sdS.plan)
               {
                  plan.push(k + "=" + sdS.plan[k]);
               }
               plan.sort();
               sdtLog("PLAN " + plan.join(" "));
               sdtLog("PILLS " + sdS.pills.join(",") + " " + _root.picers.join(","));
            }
            sdtLog("SPEED calls so far " + _root.sdtCalls);
            this.chaps = _root.chaps;
            var map = [];
            var e = 0;
            while(e < 170)
            {
               if(_root.levz[e] != undefined && _root.levz[e] != 0)
               {
                  map.push(e + "=" + _root.levz[e]);
               }
               e++;
            }
            sdtLog("FLOOR " + this.chaps + " big " + _root.big + " double " + _root.double + " dark " + _root.darks + " alt " + _root.altchap + " boss " + _root.bosss + "/" + _root.altboss + "@" + _root.bossl + " second " + _root.bosss2 + "@" + _root.bossl2 + " treasure " + _root.boner + " " + _root.boner2 + " shop " + _root.shopl + " secret " + _root.hide + " " + _root.hide2 + " rooms " + map.join(" "));
            this.rooms = this.floors + 1 < _root.sdtFrom || this.floors == undefined && _root.sdtFrom > 1 ? [] : sdtRooms(cfg[2]);
            _root.sdtTrace = "";
            this.next(2);
         }
         break;
      case 2:
         if(this.rooms.length == 0)
         {
            this.floors = this.floors > 0 ? this.floors + 1 : 1;
            if(this.floors < _root.sdtFloors)
            {
               g.newstart(false,true);
               this.next(6);
            }
            else
            {
               sdtLog("DONE t=" + getTimer());
               _root.sdtSo.flush();
               this.next(9);
            }
            return undefined;
         }
         this.room = this.rooms.shift();
         g.tar = this.room;
         g.telf = g.fra + 2;
         this.next(3);
         break;
      case 3:
         if(ready && _root.lev == this.room && g.fra >= 12 && this.n > 3)
         {
            this.seen = !this.passed[this.chaps + "/" + this.room];
            if(this.seen)
            {
               sdtLog("ROOM " + this.chaps + " " + this.room + " " + sdtThings(g,false));
            }
            this.wait = 10 + random(30);
            this.last = 0;
            this.next(4);
         }
         else if(ready && this.n > 90)
         {
            // on a floor with two bosses the game leads to the other one
            this.next(2);
         }
         break;
      case 4:
         if(this.n > this.wait && this.n % 8 == 0)
         {
            if(sdtKill(g) > 0)
            {
               this.last = this.n;
            }
         }
         // some enemies die slowly: wait longer if there was no reward yet
         if(this.n > Math.max(this.wait,this.last) + (this.last == 0 || _root.sdtTrace.indexOf(":114(") >= 0 ? 50 : 120) || this.n > 600)
         {
            // the fight may have ended in the next room, through an open door
            if(_root.lev == this.room && this.seen)
            {
               sdtLog("AFTER " + this.chaps + " " + this.room + " " + sdtThings(g,true));
            }
            sdtLog("CALLS " + this.chaps + " " + this.room + _root.sdtTrace);
            _root.sdtTrace = "";
            this.next(2);
         }
         break;
      case 6:
         _root.sdtSo.flush();
         if(this.n > 8)
         {
            this.next(1);
         }
         break;
   }
   if(this.n == 900 && this.step != 9)
   {
      sdtLog("STUCK step " + this.step + " run " + this.run + " room " + this.room + " frame " + at + " fra " + g.fra + " lev " + _root.lev);
      _root.sdtSo.flush();
   }
};

// How much time the mod takes. 20000 random numbers are more than the generator needs for a floor.
_root.sdtCalls = 0;
_global.sdtOriginal = tfmRandom;
_global.tfmRandom = function(site, n)
{
   _root.sdtCalls++;
   var r = sdtOriginal(site,n);
   var k = sdKind[site];
   // what was drawn after the room was built, and in which frame
   if(_root.a.fra >= 10 && k != sdKinds.floor && k != sdKinds.pools && k != sdKinds.load && k != sdKinds.eternal)
   {
      _root.sdtTrace += " " + _root.a.fra + ":" + site + "(" + n + ")=" + r;
   }
   return r;
};
_global.sdtSpeed = function()
{
   var s = sdStream(77);
   var t = getTimer();
   var i = 0;
   while(i < 20000)
   {
      sdNext(s,i % 300);
      i++;
   }
   sdtLog("SPEED 20000 numbers in " + (getTimer() - t) + " ms, calls so far " + _root.sdtCalls);
};
sdtSpeed();
