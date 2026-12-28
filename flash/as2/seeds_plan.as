// ---------------- Seeds: items, trinkets and pills ----------------
// The game takes items out of shared pools (_root.ittt, ittt2 - ittt10), so what lies in a room depends on the rooms
// opened before it. Here the items of all floors are planned when the run starts: every place that can have an item
// (treasure room, boss, shop, devil room, ...) gets one, none twice. giveit() still runs, but the index it draws from a
// pool is that of the planned item.
//
// Unlocks: the plan is made as if everything was unlocked. Where that gives an item the player hasn't unlocked, only that
// place gets another one. So two players with different unlocks still have mostly the same items, and the same unlocks
// (tfmSeed.unlocks) give the same run. Seeds with the "everything unlocked" bit don't look at the unlocks at all.

_global.sdPoolNames = [undefined,"ittt","ittt2","ittt3","ittt4",undefined,"ittt6","ittt7","ittt8","ittt9","ittt10"];

// places: number, pool, how many items, first and last floor
_global.sdPlaces = [[1,1,2,1,8],[2,1,1,2,8],[3,2,1,1,8],[4,2,1,2,8],[5,4,3,1,8],[6,7,3,2,8],[7,10,3,2,8],[8,7,2,1,8],[9,10,2,1,8],[10,3,2,1,8],[11,8,2,1,8],[12,2,2,1,8],[13,10,2,1,8],[14,9,2,1,8]];

// followers that shoot; the game doesn't give a fourth
_global.sdFollowers = [8,67,95,99,100,113,163,167,174,188];

// the unlocks (indices of _root.locker) that decide what can appear: items, trinkets, bosses, curses, chests
_global.sdLocks = [1,2,3,4,5,7,8,9,10,11,12,13,14,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,42,43,44,45,46,47,48,55,56,57,58,59,60,61,62,63,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,88,89,91,92,93,94,95,96,97,98];

_global.sdAllUnlocked = function()
{
   var a = [];
   var i = 0;
   while(i < 130)
   {
      a[i] = true;
      i++;
   }
   return a;
};

// copies of the pools as they are now, by number; [0] is the trinkets
_global.sdPools = function()
{
   var out = [_root.junxx.slice(0)];
   var i = 1;
   while(i < sdPoolNames.length)
   {
      if(sdPoolNames[i] != undefined)
      {
         out[i] = _root[sdPoolNames[i]].slice(0);
      }
      i++;
   }
   return out;
};

_global.sdSetPools = function(pools)
{
   _root.junxx = pools[0].slice(0);
   var i = 1;
   while(i < sdPoolNames.length)
   {
      if(sdPoolNames[i] != undefined)
      {
         _root[sdPoolNames[i]] = pools[i].slice(0);
      }
      i++;
   }
};

_global.sdMark = function(marks, list)
{
   var i = 0;
   while(i < list.length)
   {
      marks[list[i]] = true;
      i++;
   }
};

// what is in the pools with everything unlocked (full) but not with the player's unlocks (own)
_global.sdMissing = function(full, own)
{
   var has = [];
   var out = [];
   var i = 1;
   while(i < full.length)
   {
      sdMark(has,own[i]);
      i++;
   }
   i = 1;
   while(i < full.length)
   {
      var p = full[i];
      var j = 0;
      while(j < p.length)
      {
         if(!has[p[j]])
         {
            out[p[j]] = true;
         }
         j++;
      }
      i++;
   }
   return out;
};

_global.sdMakePlan = function(g)
{
   var S = sdS;
   var own = sdPools();
   var locker = _root.locker;
   _root.locker = sdAllUnlocked();
   g.itemzz();
   _root.locker = locker;
   var full = sdPools();
   S.full = full;
   S.locked = [];
   S.lockedTrinkets = [];
   if(!S.all)
   {
      S.locked = sdMissing(full,own);
      S.lockedTrinkets = sdMissing([undefined,full[0]],[undefined,own[0]]);
      sdSetPools(own);
   }
   S.plan = [];
   S.used = [];
   S.chance = [];
   // The more items that raise the stats Isaac has, the rarer the game makes them (_root.wiptz). That depends on what was
   // taken, so the plan counts the ones it has put in treasure and boss rooms instead.
   var power = _root.skiner == 6 ? -1.5 : (_root.skiner == 5 ? -0.75 : (_root.skiner == 0 ? 1 : 0));
   var floor = 1;
   while(floor <= 11)
   {
      var c = 1.2 + power * 3;
      if(_root.hardmode && power > 0)
      {
         c = c * 0.6 + power * power * 0.2;
      }
      S.chance[floor] = 1 / Math.max(0.2,c);
      var i = 0;
      while(i < sdPlaces.length)
      {
         var p = sdPlaces[i];
         var n = 0;
         while(n < p[2] && floor >= p[3] && floor <= p[4])
         {
            var place = floor * 1000 + p[0] * 10 + n;
            var id = sdPlanned(g,place,p[1],floor,false);
            S.plan[place] = id;
            S.used[id] = floor;
            if((p[0] == 1 || p[0] == 3) && n == 0 && !g.itzz(id))
            {
               power += 0.7;
            }
            n++;
         }
         i++;
      }
      floor++;
   }
   // then the places whose item isn't unlocked, so that they don't change any other
   for(var k in S.plan)
   {
      if(S.locked[S.plan[k]])
      {
         k *= 1;
         floor = Math.floor(k / 1000);
         i = 0;
         while(sdPlaces[i][0] != Math.floor(k % 1000 / 10))
         {
            i++;
         }
         S.plan[k] = sdPlanned(g,k,sdPlaces[i][1],floor,true);
      }
   }
   sdPlanPills();
};

// an item for a place: from its pool, not planned elsewhere; when the pool is used up, one from at least two floors ago
_global.sdPlanned = function(g, place, pool, floor, unlockedOnly)
{
   var S = sdS;
   var list = S.full[pool];
   var s = sdStream(sdMix(sdMix(S.key,unlockedOnly ? 5 : 4),place));
   var id = list[0];
   var tries = 0;
   while(tries < 200)
   {
      id = list[Math.floor(sdNext(s,0) * list.length)];
      var used = S.used[id];
      if((used == undefined || tries > 80 && used < floor - 1) && !(unlockedOnly && S.locked[id]))
      {
         if(tries > 60 || g.itzz(id) || sdNext(s,1) < S.chance[floor])
         {
            return id;
         }
      }
      tries++;
   }
   // small pools (libraries): anything that is unlocked
   tries = 0;
   while(tries < 200 && unlockedOnly && S.locked[id])
   {
      id = list[Math.floor(sdNext(s,0) * list.length)];
      tries++;
   }
   return id;
};

// the place of an item drawn from a pool in the current room, or 0
_global.sdPlace = function(pool)
{
   var n = _root.lev;
   switch(pool)
   {
      case 1:
         return n == _root.boner ? 1 : (n == _root.boner2 ? 2 : 0);
      case 2:
         return n == _root.bossl ? 3 : (n == _root.bossl2 ? 4 : (n == _root.chamb ? 12 : 0));
      case 3:
         return n == _root.hide ? 10 : 0;
      case 4:
         return n == _root.shopl ? 5 : 0;
      case 7:
         return n == 166 ? 6 : (n == _root.cus ? 8 : 0);
      case 8:
         return n == _root.chamb ? 11 : 0;
      case 9:
         return n == _root.lib ? 14 : 0;
      case 10:
         return n == 166 ? 7 : (n == _root.cus ? 9 : (n == _root.chamb ? 13 : 0));
   }
   return 0;
};

// would the game's itz() take this item?
_global.sdTakes = function(id)
{
   if(!(id > 0) || _root.ups[id])
   {
      return false;
   }
   var n = 0;
   var follower = false;
   var i = 0;
   while(i < sdFollowers.length)
   {
      n += _root.ups[sdFollowers[i]];
      follower = follower || sdFollowers[i] == id;
      i++;
   }
   return !follower || n <= 2;
};

// The game draws an index into a pool. Returns the index of the planned item, or for items that aren't planned (chests,
// beggars, rerolls) of one picked from the room's stream. n: the length of the pool
_global.sdItem = function(g, pool, n)
{
   var S = sdS;
   var room = sdRoom();
   var count = room.items[pool] > 0 ? room.items[pool] : 0;
   room.items[pool] = count + 1;
   var place = S.again > 0 ? 0 : sdPlace(pool);
   var id = 0;
   if(place > 0)
   {
      id = S.plan[_root.chaps * 1000 + place * 10 + count];
   }
   if(!sdTakes(id))
   {
      id = sdSpare(g,sdMix(sdMix(room.key,100 + pool),count),pool);
      if(id == 0)
      {
         id = sdSpare(g,sdMix(sdMix(room.key,200 + pool),count),1);
      }
      if(id == 0)
      {
         return random(n);
      }
   }
   var list = _root[sdPoolNames[pool]];
   // The game takes the item out of the pool, except for these two. Adding it first keeps the pool as it was.
   if(pool == 9 || pool == 10)
   {
      var i = 0;
      while(i < list.length)
      {
         if(list[i] == id)
         {
            return i;
         }
         i++;
      }
   }
   list.push(id);
   return list.length - 1;
};

_global.sdSpare = function(g, key, pool)
{
   var S = sdS;
   var list = S.full[pool];
   var s = sdStream(key);
   var tries = 0;
   while(tries < 200)
   {
      var id = list[Math.floor(sdNext(s,0) * list.length)];
      if(sdTakes(id) && !S.locked[id] && (S.used[id] == undefined || tries > 60))
      {
         if(tries > 40 || g.itzz(id) || sdNext(s,1) < S.chance[_root.chaps])
         {
            return id;
         }
      }
      tries++;
   }
   return 0;
};

// trinkets: any that is unlocked and not held. The list stays complete, so earlier trinkets make no difference.
_global.sdTrinket = function(stream, site)
{
   var S = sdS;
   var list = S.full[0];
   var id = list[0];
   var tries = 0;
   while(tries < 100)
   {
      id = list[Math.floor(sdNext(stream,site) * list.length)];
      if(!S.lockedTrinkets[id] && id != _root.trix && id != _root.atrix)
      {
         break;
      }
      tries++;
   }
   _root.junxx.push(id);
   return _root.junxx.length - 1;
};

// ------------------------------------------------------------------ pills

// The game chooses the effect of a pill colour when the first pill of it is taken: it goes through this list, each effect
// with a chance of 1 in n, and leaves out the ones other colours have. So the order of the pills would matter. Here every
// colour gets its effect when the run starts.
_global.sdPillChances = [[1,10],[12,13],[13,17],[14,17],[2,15],[3,15],[4,10],[5,20],[6,9],[7,7],[8,6],[9,3.5],[10,3],[11,3],[17,3]];

_global.sdPlanPills = function()
{
   var S = sdS;
   var s = sdStream(sdMix(S.key,6));
   S.pills = [];
   S.pillPlanned = [];
   S.pillTry = [];
   S.pillStreams = [];
   var color = 1;
   while(color <= 6)
   {
      var effect = 0;
      while(effect == 0 || S.pillPlanned[effect])
      {
         effect = 126;
         var i = 0;
         while(i < sdPillChances.length)
         {
            if(sdNext(s,0) * sdPillChances[i][1] < 1)
            {
               effect = sdPillChances[i][0];
               break;
            }
            i++;
         }
      }
      S.pillPlanned[effect] = true;
      S.pills[color] = effect;
      color++;
   }
};

// is effect a after effect b in the list?
_global.sdPillAfter = function(a, b)
{
   var i = 0;
   while(i < sdPillChances.length)
   {
      if(sdPillChances[i][0] == a)
      {
         return false;
      }
      if(sdPillChances[i][0] == b)
      {
         return true;
      }
      i++;
   }
   return false;
};

// effect: the one this random number stands for (it is chosen by returning 0), -1: the good or the bad version of an
// effect, -2: a second chance for the one before
_global.sdPill = function(effect, site, n)
{
   var S = sdS;
   var c = _root.pilc;
   if(S.pillStreams[c] == undefined)
   {
      S.pillStreams[c] = sdStream(sdMix(sdMix(S.key,7),c));
      S.pillTry[c] = 0;
   }
   var want = S.pills[c];
   var first = S.pillTry[c] == 0;
   // the game doesn't allow some effects at times (health up at full health): then the next one no other colour has
   var chosen = first && (effect == want || effect > 0 && sdPillAfter(effect,want) && !S.pillPlanned[effect]);
   if(effect == 17 || chosen)
   {
      // chosen, or the end of the list: if the game goes through it again, the effect was taken, and it is left to chance
      S.pillTry[c]++;
   }
   if(effect == -1 || !first)
   {
      return Math.floor(sdNext(S.pillStreams[c],site) * n);
   }
   return chosen ? 0 : n - 1;
};
