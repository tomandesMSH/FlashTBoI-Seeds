// ---------------- Seeds: Flash edition ----------------
// Compiled on its own (after the generated seeds_data.as: what each random number of the game decides) by
// flash/tools/make_payload.py; the patcher inserts it into frame 1 of the game's root timeline, after the game's own
// script, and turns the game's random numbers that matter into calls of tfmRandom() and tfmMathRandom().
//
// Every such place in the game ("site") has a kind (data/sites.json). The kind says which stream its numbers come from:
//   pools, run     the run: item pools, pill colours
//   floor          the floor: layout, curses, bosses, special rooms
//   load           the room, while it is being built; afterwards (fights) the game's own random numbers
//   pickup, trinket  the room while it is being built, else the event that made the pickup, else the room
//   event ...      one event: a room's reward, a chest, a champion, a miniboss, a destroyed poop. Events have their own
//                  key, so it doesn't matter in which order they happen
//   room, keep     things done again and again in a room (slot machines) or on a floor (teleports): the n-th result is fixed
//   item           the item plan (seeds_plan.as)
// Within a stream every site has its own sequence, so a number that is only drawn sometimes doesn't shift the others.
// Everything else (particles, sounds, tears, how enemies move) isn't touched and stays random.

_global.sdS = {code:"", entered:"", daily:false, all:false, wantAll:false, runs:0};

// ------------------------------------------------------------------ numbers

// Flash calculates with doubles, so 32-bit multiplication is done in halves. All values stay signed 32-bit integers.
_global.sdMul = function(a, high, low)
{
   var lo = a & 65535;
   var t = lo * low;
   var r = t % 65536;
   return ((t - r) / 65536 + (a >>> 16) * low + lo * high) % 65536 << 16 | r;
};

// mixes the integer v into the hash h (the finalizer of MurmurHash3)
_global.sdMix = function(h, v)
{
   h ^= v ^ 0x1E3779B9;
   h ^= h >>> 16;
   h = sdMul(h,0x85EB,0xCA6B);
   h ^= h >>> 13;
   h = sdMul(h,0xC2B2,0xAE35);
   return h ^ h >>> 16;
};

// a stream: its key and the state of every site's sequence, made when it is first used
_global.sdStream = function(key)
{
   return {key:key, at:[]};
};

// the next number of a site's sequence, over 0 and under 1 (a Lehmer generator: fast enough for the floor generator)
_global.sdNext = function(stream, site)
{
   var x = stream.at[site];
   if(x == undefined)
   {
      x = (sdMix(stream.key,site) >>> 1) % 2147483646 + 1;
   }
   x = x * 48271 % 2147483647;
   stream.at[site] = x;
   return x / 2147483647;
};

// ------------------------------------------------------------------ seeds

// A seed is 8 characters of Rebirth's alphabet, 40 bits: 32 bits of seed, 1 bit "everything unlocked", 7 check bits.
_global.sdAlphabet = "ABCDEFGHJKLMNPQRSTWXYZ01234V6789";

_global.sdCheck = function(high, low, all)
{
   return sdMix(sdMix(sdMix(7,high),low),all ? 1 : 0) & 127;
};

_global.sdEncode = function(high, low, all)
{
   var bits = [high >> 11, high >> 6 & 31, high >> 1 & 31, (high & 1) << 4 | low >> 12, low >> 7 & 31, low >> 2 & 31];
   var check = sdCheck(high,low,all);
   bits.push((low & 3) << 3 | (all ? 4 : 0) | check >> 5,check & 31);
   var s = "";
   var i = 0;
   while(i < 8)
   {
      s += sdAlphabet.charAt(bits[i]);
      i++;
   }
   return s;
};

// characters that aren't in the alphabet are read as the ones they look like; spaces and dashes are left out
_global.sdClean = function(text)
{
   var out = "";
   text = text.toUpperCase();
   var i = 0;
   while(i < text.length)
   {
      var c = text.charAt(i);
      c = c == "O" ? "0" : (c == "I" ? "1" : (c == "U" ? "V" : (c == "5" ? "S" : c)));
      if(sdAlphabet.indexOf(c) >= 0)
      {
         out += c;
      }
      i++;
   }
   return out;
};

// {code, high, low, all}, or undefined if it isn't a seed
_global.sdDecode = function(text)
{
   var code = sdClean(text);
   if(code.length != 8)
   {
      return undefined;
   }
   var b = [];
   var i = 0;
   while(i < 8)
   {
      b.push(sdAlphabet.indexOf(code.charAt(i)));
      i++;
   }
   var seed = {code:code};
   seed.high = b[0] << 11 | b[1] << 6 | b[2] << 1 | b[3] >> 4;
   seed.low = (b[3] & 15) << 12 | b[4] << 7 | b[5] << 2 | b[6] >> 3;
   seed.all = (b[6] & 4) != 0;
   return ((b[6] & 3) << 5 | b[7]) == sdCheck(seed.high,seed.low,seed.all) ? seed : undefined;
};

_global.sdRandomCode = function(all)
{
   return sdEncode(random(65536),random(65536) ^ getTimer() & 65535,all);
};

_global.sdToday = function()
{
   var d = new Date();
   var m = d.getUTCMonth() + 1;
   var day = d.getUTCDate();
   return d.getUTCFullYear() + "-" + (m < 10 ? "0" : "") + m + "-" + (day < 10 ? "0" : "") + day;
};

// The daily seed: the same for everybody on the same day in UTC, with everything unlocked. date: "2026-12-28"
_global.sdDailyCode = function(date)
{
   var p = date.split("-");
   var h = sdMix(sdMix(sdMix(20111,p[0] * 1),p[1] * 1),p[2] * 1);
   return sdEncode(h >>> 16,h & 65535,true);
};

// "ABCD EFGH", as Rebirth writes them
_global.sdPretty = function(code)
{
   return code.substr(0,4) + " " + code.substr(4);
};

// ------------------------------------------------------------------ the run, its floors and rooms

// newstats() makes a new _root.picers (pill colours) before anything else, which marks a new run
_global.sdNewRun = function()
{
   var S = sdS;
   S.picers = _root.picers;
   S.runs++;
   S.day = "";
   if(S.daily)
   {
      S.day = sdToday();
      S.code = sdDailyCode(S.day);
   }
   else if(S.entered != "")
   {
      S.code = S.entered;
   }
   else
   {
      S.code = sdRandomCode(S.wantAll);
   }
   var seed = sdDecode(S.code);
   S.all = seed.all;
   // what is unlocked during the run counts from the next one
   S.locks = S.all ? sdAllUnlocked() : _root.locker.slice(0);
   // characters have their own runs, as in Rebirth
   S.key = sdMix(sdMix(sdMix(1,seed.high),seed.low),_root.skiner > 0 ? _root.skiner : 0);
   S.run = sdStream(sdMix(S.key,1));
   S.pools = sdStream(sdMix(S.key,3));
   S.visits = [];
   S.plan = undefined;
   S.rooms = [];
   S.event = undefined;
   sdPublish();
};

// for Run History and other mods
_global.sdPublish = function()
{
   var S = sdS;
   _root.tfmSeed = {code:S.code, chosen:S.daily || S.entered != "", daily:S.day, all:S.all, character:_root.skiner, unlocks:S.all ? "" : sdUnlocks()};
};

// The unlocks that change what can appear, as three characters: two players with the same ones get the same run.
_global.sdUnlocks = function()
{
   var h = 3;
   var i = 0;
   while(i < sdLocks.length)
   {
      h = sdMix(h,sdS.locks[sdLocks[i]] ? sdLocks[i] : 0);
      i++;
   }
   return sdAlphabet.charAt(h & 31) + sdAlphabet.charAt(h >> 5 & 31) + sdAlphabet.charAt(h >> 10 & 31);
};

// The floor generator runs in the frame script of a new game clip. A floor made again (Forget Me Now) is another floor.
_global.sdNewFloor = function(g)
{
   var S = sdS;
   sdFloorDone();
   g.sdFloor = true;
   var chaps = _root.chaps;
   var again = S.visits[chaps] > 0 ? S.visits[chaps] : 0;
   S.visits[chaps] = again + 1;
   S.again = again;
   S.floorKey = sdMix(sdMix(sdMix(S.key,2),chaps),again);
   S.gen = sdStream(sdMix(S.floorKey,1));
   S.keep = sdStream(sdMix(S.floorKey,2));
   S.rooms = [];
   S.event = undefined;
   if(S.plan == undefined)
   {
      sdMakePlan(g);
   }
   // the generator only reads the unlocks
   S.locker = _root.locker;
   _root.locker = S.locks;
};

// While the rooms are chosen, the generator also looks at how the player is doing. These are drawn from the seed
// instead, so the map doesn't depend on it; sdFloorDone() puts the real values back before the script goes on.
_global.sdFloorBegin = function()
{
   var S = sdS;
   var k = sdStream(sdMix(S.floorKey,3));
   S.hold = [_root.fullhp,_root.coins,_root.lastdev,_root.bookster,_root.demonz];
   _root.fullhp = sdNext(k,1) < 0.5;
   _root.coins = sdNext(k,2) < 0.7 ? 5 : 0;
   _root.lastdev = sdNext(k,3) < 0.4 && _root.chaps > 2 ? 1 : undefined;
   _root.bookster = false;
   S.demonz = _root.demonz = _root.demonz == 0 && _root.chaps > 2 ? 1 : _root.demonz;
};

_global.sdFloorDone = function()
{
   var S = sdS;
   var h = S.hold;
   if(h != undefined)
   {
      S.hold = undefined;
      _root.fullhp = h[0];
      _root.coins = h[1];
      _root.lastdev = h[2];
      _root.bookster = h[3];
      if(_root.demonz == S.demonz)
      {
         _root.demonz = h[4];
      }
   }
   if(S.locker != undefined)
   {
      _root.locker = S.locker;
      S.locker = undefined;
   }
};

// what is remembered of a room until the end of the floor
_global.sdRoom = function()
{
   var S = sdS;
   var r = S.rooms[_root.lev];
   if(r == undefined)
   {
      var key = sdMix(sdMix(S.floorKey,4),_root.lev);
      r = S.rooms[_root.lev] = {key:key, seq:sdStream(sdMix(key,1)), items:[], chests:[], rewards:0};
   }
   return r;
};

// the room is being built: its first frames, before anything can be done in it
_global.sdLoading = function(g)
{
   return !(g.fra >= 10);
};

// Built the same way at every visit. Enemies have their own streams (spuz is the game's number of the enemy in the room).
_global.sdLoad = function(g)
{
   if(g.sdLoads == undefined)
   {
      g.sdLoads = [];
   }
   var n = g.spuz > 0 ? g.spuz : 0;
   var s = g.sdLoads[n];
   if(s == undefined)
   {
      s = g.sdLoads[n] = sdStream(sdMix(sdMix(sdRoom().key,2),n));
   }
   return s;
};

// ------------------------------------------------------------------ events

// The game clip is a new one in every room, but it can't be told from the last one by comparing them.
_global.sdEnter = function(g)
{
   if(!g.sdEntered)
   {
      g.sdEntered = true;
      sdS.event = undefined;
   }
};

_global.sdEvent = function(g, type, id)
{
   var S = sdS;
   sdEnter(g);
   var e = S.event;
   if(e == undefined || e.type != type || e.id != id)
   {
      e = S.event = sdStream(sdMix(sdMix(sdMix(sdRoom().key,3),type),id));
      e.type = type;
      e.id = id;
   }
   e.fra = g.fra;
   return e;
};

// the stream of the event going on in this frame, else the room's
_global.sdNow = function(g)
{
   sdEnter(g);
   var e = sdS.event;
   return e != undefined && e.fra == g.fra ? e : sdRoom().seq;
};

// ------------------------------------------------------------------ what the game calls

// the stream for a site, or undefined: the game's own random number
_global.sdStreamFor = function(site, kind, g)
{
   var S = sdS;
   if(_root.picers != S.picers)
   {
      sdNewRun();
   }
   switch(kind)
   {
      case sdKinds.floor:
         if(!g.sdFloor)
         {
            sdNewFloor(g);
         }
         if(site == sdSites.floorBegin)
         {
            sdFloorBegin();
         }
         else if(site == sdSites.floorEnd)
         {
            sdFloorDone();
         }
         return S.gen;
      case sdKinds.run:
         return S.run;
      case sdKinds.pools:
         // itemzz() fills the item pools; the same way every time
         if(site == sdSites.poolsBegin)
         {
            S.pools = sdStream(sdMix(S.key,3));
         }
         return S.pools;
      case sdKinds.load:
         return sdLoading(g) ? sdLoad(g) : undefined;
      case sdKinds.eternal:
         if(!sdLoading(g))
         {
            return undefined;
         }
         // hard mode counts up to the next eternal enemy over the rooms of a run; here every room has its own count
         if(!g.sdEternal)
         {
            g.sdEternal = true;
            _root.eterns = _root.hardmode ? 2 + 1.8 * sdNext(sdStream(sdMix(sdRoom().key,4)),0) : _root.eterns;
         }
         return sdLoad(g);
      case sdKinds.pickup:
         return sdLoading(g) ? sdLoad(g) : sdNow(g);
      case sdKinds.event:
         return sdNow(g);
      case sdKinds.room:
         return sdRoom().seq;
      case sdKinds.keep:
         return S.keep;
      case sdKinds.reward:
         return sdEvent(g,1,sdRoom().rewards++);
      case sdKinds.chest:
         // the n-th chest of its kind opened in the room
         var c = sdRoom().chests;
         var f = g.trg.d._currentframe > 0 ? g.trg.d._currentframe * 10 + (g.trg.gold ? 1 : 0) : 0;
         c[f] = c[f] > 0 ? c[f] + 1 : 1;
         return sdEvent(g,2,f * 100 + c[f]);
      case sdKinds.champion:
         return sdEvent(g,3,g.trg.trg.spuz > 0 ? g.trg.trg.spuz : g.trg.spuz);
      case sdKinds.miniboss:
         return sdEvent(g,4,g.trg.s);
      case sdKinds.tile:
         // poops and fires are named after their place in the room
         return sdEvent(g,5,Math.round(g.trg2.xp) * 1000 + Math.round(g.trg2.yp));
      case sdKinds.door:
         // one roll for the devil or angel room of a floor, whenever it is asked for
         return sdStream(sdMix(S.floorKey,5));
   }
   return undefined;
};

_global.tfmRandom = function(site, n)
{
   if(!(n >= 1))
   {
      return random(n);
   }
   var kind = sdKind[site];
   var g = _root.a;
   if(kind == sdKinds.item)
   {
      return sdItem(g,sdArg[site],n);
   }
   if(kind == sdKinds.trinket)
   {
      return sdTrinket(sdLoading(g) ? sdLoad(g) : sdNow(g),site);
   }
   if(kind == sdKinds.pill)
   {
      return sdPill(sdArg[site],site,n);
   }
   if(kind == sdKinds.accept)
   {
      // the plan has decided already: never 0, which would skip the item
      return n - 1;
   }
   var s = sdStreamFor(site,kind,g);
   if(s == undefined)
   {
      return random(n);
   }
   if(sdS.all && sdAllN[site] > 0)
   {
      // chances that depend on the unlocks
      n = sdAllN[site];
   }
   return Math.floor(sdNext(s,sdAs[site] > 0 ? sdAs[site] : site) * Math.floor(n));
};

_global.tfmMathRandom = function(site)
{
   if(sdKind[site] == sdKinds.accept)
   {
      return 0;
   }
   var s = sdStreamFor(site,sdKind[site],_root.a);
   return s == undefined ? Math.random() : sdNext(s,site);
};
