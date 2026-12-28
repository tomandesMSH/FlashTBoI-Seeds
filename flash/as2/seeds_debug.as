// ---------------- Seeds: TEST-ONLY script (built only with build.py --debug) ----------------
// Plays the same seed several times by itself: every room of the first floors, in another order each time, killing
// everything after another time. What it finds goes to the SharedObjects "tfm_sdtest0" - "tfm_sdtest4"; tools/test/compare.py compares the
// runs. It changes the save (so): tools/test/run.ps1 backs it up and puts it back.
// One player plays one run: run.ps1 starts a copy of the SWF for each, whose name ends with
// the number of floors to play (one digit) and the number of the run.
_root.sdtPart = _root._url.charCodeAt(_root._url.length - 5) - 48;
_root.sdtSo = SharedObject.getLocal("tfm_sdtest" + _root.sdtPart,"/");
_root.sdtSo.clear();
_root.sdtSo.data.log = "";
_root.sdtFloors = _root._url.charCodeAt(_root._url.length - 6) - 48;
_root.sdtRuns = [["SDTESTAA",0,"up"],["SDTESTAA",0,"down"],["SDTESTAA",0,"mixed"],["SDTESTBB",0,"up"],["SDTESTAA",1,"up"]];
_root.so.data.full = false;
_root.eidApplyDisplay();
_quality = "LOW";

_global.sdtLog = function(s)
{
   _root.sdtSo.data.log += s + "\n";
};

// a valid code from 6 fixed characters
_global.sdtCode = function(s)
{
   var h = sdMix(sdMix(5,s.charCodeAt(6)),s.charCodeAt(7));
   return sdEncode(h >>> 16,h & 65535,true);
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
   switch(this.step)
   {
      case 0:
         if(at == 6 || at == 7 || at == 8)
         {
            _root.gotoAndStop("menu");
         }
         if(at == 5 && this.n > 60)
         {
            sdS.entered = sdtCode(cfg[0]);
            _root.men.men.cha.skiner = cfg[1];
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
               sdtLog("RUN " + this.run + " " + cfg[2] + " " + sdS.code + " character " + cfg[1] + " t=" + getTimer());
               var plan = [];
               for(var k in sdS.plan)
               {
                  plan.push(k + "=" + sdS.plan[k]);
               }
               plan.sort();
               sdtLog("PLAN " + plan.join(" "));
               sdtLog("PILLS " + sdS.pills.join(",") + " " + _root.picers.join(","));
            }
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
            this.rooms = sdtRooms(cfg[2]);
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
            sdtLog("ROOM " + this.chaps + " " + this.room + " " + sdtThings(g,false));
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
         if(this.n > Math.max(this.wait,this.last) + 50 || this.n > 600)
         {
            sdtLog("AFTER " + this.chaps + " " + this.room + " " + sdtThings(g,true));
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
