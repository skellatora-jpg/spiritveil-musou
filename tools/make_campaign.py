#!/usr/bin/env python3
"""Author missions 2 to 12 and write godot/data/campaign.json.

Mission 1 still comes from the prototype (data/missions.js via export_data.mjs). These use the same
trigger and action format, documented in godot/scripts/battle/mission_script.gd.
Writing rule: every line a player reads should sound like a person wrote it. No em or en dashes.

Run: python tools/make_campaign.py
"""
import json, os, math

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot', 'data', 'campaign.json')


# ---------------------------------------------------------------- small helpers
def base(id, name, x, z, owner, mx=8, rate=9, troops=None, keeper=None, r=12, **kw):
    b = {'id': id, 'name': name, 'x': x, 'z': z, 'owner': owner, 'max': mx, 'rate': rate, 'r': r}
    if troops: b['troops'] = troops
    if keeper: b['keeper'] = keeper
    b.update(kw)
    return b

def say(who, text, mood='battle'):
    return {'say': [who, text, mood]}

def obj(id, text, target=None, main=True, prog=None):
    o = {'id': id, 'text': text, 'main': main}
    if target is not None: o['target'] = target
    if prog: o['prog'] = prog
    return {'objective': o}

def ev(id, when, *do, delay=None, once=True, every=None):
    e = {'id': id, 'when': when, 'do': list(do)}
    if delay: e['delay'] = delay
    if not once:
        e['once'] = False
        e['every'] = every or 20
    return e

def officer(id, x, z, faction=None, troops=8, troop=None, tag=None, post=None, announce=True, **kw):
    o = {'id': id, 'x': x, 'z': z, 'troops': troops, 'announce': announce}
    if faction: o['faction'] = faction
    if troop: o['troop'] = troop
    if tag: o['tag'] = tag
    if post: o['post'] = post
    o.update(kw)
    return {'spawnOfficer': o}

def ally(id, x, z, post=None, troops=6, troop='compactMilitia'):
    return officer(id, x, z, faction='compact', troops=troops, troop=troop, post=post or [x, z], announce=False)

def troops(troop, n, x, z, faction, tag=None, spread=6, goal=None, **kw):
    t = {'troop': troop, 'n': n, 'x': x, 'z': z, 'faction': faction, 'spread': spread}
    if tag: t['tag'] = tag
    if goal: t['goal'] = goal
    t.update(kw)
    return {'spawnTroops': t}

def boss(id, x, z, troops_=None, **kw):
    b = {'id': id, 'x': x, 'z': z}
    if troops_: b['troops'] = troops_
    b.update(kw)
    return {'spawnBoss': b}

def win(boss_id, text, *extra):
    return ev('win', {'signal': 'bossDefeated:' + boss_id}, *extra, {'victory': text}, delay=2.5)

def ring(cx, cz, r, n, a0=0.0):
    return [[round(cx + math.sin(a0 + i / n * math.tau) * r), round(cz + math.cos(a0 + i / n * math.tau) * r)] for i in range(n)]


M = []

# ================================================================ M2
M.append({
    'id': 'm2', 'vol': 1, 'num': 2, 'title': 'Direfang at the Milestone', 'chapter': 'Vol. I, Ch. 3-4',
    'biome': 'highlands', 'size': 360, 'art': 'assets/art/rovan.jpg',
    'desc': "Vornen's raiders have taken the grave-iron caravan at the Milestone. Rovan wants it back, and he wants it back before his brother's name gets on it.",
    'party': {'required': ['rovan'], 'max': 2}, 'unlocks': ['m3'], 'recLv': 3,
    'start': [0, 150], 'startFace': math.pi, 'defaultTroops': {'traitor': ['graveRaider', 'graveRaider', 'raiderArcher', 'corruptWolf']},
    'paths': [[[0, 150], [0, 60], [-20, 0], [0, -60], [0, -140]], [[-20, 0], [-110, 10]], [[-20, 0], [90, -20]]],
    'walls': [], 'setpieces': [{'type': 'tower', 'x': 40, 'z': -150, 's': 0.8}],
    'bases': [
        base('camp', 'Compact Camp', 0, 145, 'compact', mx=6, allyTroops=['highlander', 'compactMilitia']),
        base('ford', 'Milestone Ford', -20, 40, 'traitor', mx=10),
        base('westCairn', 'West Cairn', -110, 10, 'traitor', mx=8),
        base('eastCairn', 'East Cairn', 90, -20, 'traitor', mx=8),
        base('caravan', 'The Caravan', 0, -60, 'traitor', mx=12, rate=8),
        base('chiefCamp', "Chief's Camp", 0, -140, 'traitor', mx=10, noSpawn=False),
    ],
    'script': [
        ev('open', {'start': True},
           {'banner': ['DIREFANG AT THE MILESTONE', 'The Direfen Highlands']},
           say('rovan', "That's grave-iron on those wagons. My clan's iron. Vornen's been selling it by the cartload.", 'angry'),
           say('kaede', "Then we take the ford first. They can't move wagons through a fight.", 'calm'),
           ally('allyKaede', 6, 140, post=[0, 120]),
           obj('ford', 'Take Milestone Ford', 'base:ford'),
           {'hint': "Beat a base's captain to take the base. Taken bases send soldiers forward for you."}),
        ev('ford', {'baseOwner': ['ford', 'compact']},
           {'complete': 'ford'},
           say('rovan', 'Good. Now the cairns. They signal the caravan from up there.', 'calm'),
           obj('cairns', 'Take both cairns', ['base:westCairn', 'base:eastCairn']),
           obj('caravan', 'Retake the grave-iron caravan', 'base:caravan')),
        ev('cairnW', {'baseOwner': ['westCairn', 'compact']}, say('kaede', 'West cairn is ours.', 'calm')),
        ev('cairns', {'all': ['baseOwner:westCairn:compact', 'baseOwner:eastCairn:compact']},
           {'complete': 'cairns'}, say('rovan', "No more signals. They're blind down there.", 'calm'), {'basePush': ['ford', 0, -60]}),
        ev('chief', {'baseOwner': ['caravan', 'compact']},
           {'complete': 'caravan'},
           say('Raider Chief', "You want the iron, Direfang? Come and pull it off my chain.", 'angry'),
           say('rovan', 'Gladly.', 'angry'),
           obj('boss', 'Defeat the Raider Chief', 'officer:raiderChief'),
           officer('raiderChief', 0, -135, faction='traitor', troops=12, troop='graveRaider', tag='chief', hpMul=3.0)),
        ev('pressure', {'time': 90}, troops('corruptWolf', 8, -110, -60, 'traitor', goal=[0, 40]),
           say('kaede', 'Wolves on the west road! They look wrong, Rovan.', 'worried'),
           say('rovan', "Vornen's been feeding them his pact. Cut them down, they're not wolves anymore.", 'angry')),
        ev('win', {'signal': 'officerDefeated:raiderChief'},
           say('rovan', "That's one of his. He'll know we're coming now. Good.", 'calm'),
           {'victory': 'The caravan is back in Compact hands.'}, delay=2.5),
    ],
})

# ================================================================ M3
M.append({
    'id': 'm3', 'vol': 1, 'num': 3, 'title': 'The Road Tax of Saints', 'chapter': 'Vol. I, Ch. 5-6',
    'biome': 'basin', 'size': 380, 'art': 'assets/art/gwynir.jpg',
    'desc': "Haven has put a toll on the Pilgrim Road, and the toll is memory. Get the refugees through, and don't let the Saint touch them.",
    'party': {'required': ['kaede'], 'max': 3}, 'unlocks': ['m4'], 'recLv': 5,
    'start': [-150, 140], 'startFace': 2.4, 'defaultTroops': {'haven': ['havenFootman', 'purgationInfantry', 'havenArcher']},
    'paths': [[[-150, 140], [-80, 80], [0, 40], [10, 0], [50, 0], [120, -100], [150, -150]], [[0, 40], [-60, -60]]],
    'walls': [{'id': 'tollN', 'x': 30, 'z': 26, 'w': 3, 'd': 38, 'h': 8},
              {'id': 'tollS', 'x': 30, 'z': -26, 'w': 3, 'd': 38, 'h': 8},
              {'id': 'tollGate', 'name': 'The Toll Gate', 'x': 30, 'z': 0, 'w': 3, 'd': 14, 'h': 8, 'gate': True, 'open': False}],
    'setpieces': [{'type': 'tower', 'x': 70, 'z': 30, 's': 1.1}],
    'bases': [
        base('start', 'Pilgrim Camp', -150, 140, 'compact', mx=6),
        base('shrine', 'Wayside Shrine', -60, -60, 'haven', mx=8),
        base('toll', 'Toll House', 80, -40, 'haven', mx=12),
        base('chapel', 'Saint\'s Chapel', 150, -150, 'haven', mx=10, noSpawn=True),
    ],
    'escortGoal': [150, -150, 18],
    'script': [
        ev('open', {'start': True},
           {'banner': ['THE ROAD TAX OF SAINTS', 'The Pilgrim Road']},
           say('Pilgrim', "They're taking names at the toll. People go in and come out smiling. They don't remember their kids.", 'worried'),
           say('kaede', "Nobody pays that toll today. Stay close to me and keep walking.", 'calm'),
           ally('allyRovan', -140, 130, post=[-80, 80]), ally('allyGwynir', -155, 125, post=[-90, 90], troop='highlander'),
           obj('escort', 'Get the pilgrims past the toll', 'pilgrims', prog='arrived:pilgrims:10'),
           troops('refugee', 12, -150, 130, 'compact', tag='pilgrims', spread=5, needEscort=True,
                  route=[[-80, 80], [0, 40], [10, 0], [50, 0], [120, -100], [150, -150]]),
           {'hint': "Pilgrims only move when you're close. The toll gate opens when you beat the toll captain."}),
        ev('lieut', {'reach': [0, 40, 30]},
           say('Valerius', 'Turn back. The Synod offers peace at the end of this road. You are refusing it for them.', 'calm'),
           say('kaede', "They can refuse it themselves. That's the whole point.", 'angry'),
           officer('havenLieutenant', 14, 4, faction='haven', troops=10, troop='purgationInfantry', tag='tollCaptain'),
           obj('toll', 'Beat the toll captain to open the gate', 'tollCaptain')),
        ev('gate', {'signal': 'officerDefeated:havenLieutenant'}, {'complete': 'toll'}, {'openGate': 'tollGate'},
           say('gwynir', 'Gate is open. I saw what they were writing in that ledger. I froze it. Someone should read it later.', 'calm')),
        ev('valerius', {'civArrived': {'tag': 'pilgrims', 'at': [120, -100, 30], 'n': 6}},
           say('Valerius', 'Then I will carry the toll to you myself.', 'angry'),
           boss('valerius', 120, -60, [{'troop': 'purgationInfantry', 'n': 10, 'x': 120, 'z': -60, 'faction': 'haven'}]),
           obj('valerius', 'Defeat Captain Valerius', 'boss:valerius')),
        ev('elian', {'signal': 'bossDefeated:valerius'},
           say('Saint Elian', "Enough. Nobody else needs to get hurt. Let me take the pain off them. That's all this is.", 'calm'),
           say('kaede', "That's what you call it?", 'angry'),
           {'setBase': ['chapel', 'compact']},
           boss('saintElian', 175, -90, [{'troop': 'measuredRifle', 'n': 6, 'x': 178, 'z': -84, 'faction': 'haven'}]),
           obj('elian', 'Drive off Saint Elian', 'boss:saintElian')),
        ev('elianRetreat', {'bossHp': ['saintElian', 0.5]},
           say('Saint Elian', "...You really mean it. All of them, every awful thing, you want them to keep it.", 'worried'),
           say('kaede', 'I want them to choose.', 'calm'),
           {'retreatTag': 'boss:saintElian'}, {'complete': 'elian'}, {'signal': 'elianGone'}),
        ev('lost', {'civLost': 7}, say('kaede', "We're losing too many. Fall back!", 'worried'), {'defeat': 'Too many pilgrims were taken.'}),
        ev('win', {'all': ['elianGone', 'objectiveDone:escort']}, {'victory': 'The pilgrims made it through with their memories.'}, delay=2.0),
        ev('escortDone', {'civArrived': {'tag': 'pilgrims', 'at': [150, -150, 18], 'n': 10}}, {'complete': 'escort'}),
    ],
})

# ================================================================ M4
M.append({
    'id': 'm4', 'vol': 1, 'num': 4, 'title': 'The Web Court', 'chapter': 'Vol. I, Ch. 8-11',
    'biome': 'mire', 'size': 360, 'art': 'assets/art/nymra.jpg',
    'desc': 'Seraphim Knights fall on the party in the Mire. The only way out is through the Web-Court, and Queen Nymra wants to see what they are worth first.',
    'party': {'required': ['gwynir'], 'max': 3}, 'unlocks': ['m5'], 'recLv': 7,
    'start': [0, 140], 'startFace': math.pi, 'defaultTroops': {'haven': ['seraphKnight', 'havenFootman', 'havenArcher'], 'web': ['spiderling']},
    'paths': [[[0, 140], [0, 40], [40, -40], [0, -130]], [[0, 40], [-90, 0]]],
    'walls': [], 'setpieces': [],
    'bases': [
        base('landing', 'Reed Landing', 0, 135, 'compact', mx=6),
        base('ambush', 'Sunken Causeway', 0, 40, 'haven', mx=12, rate=7),
        base('lantern', 'Third Lantern', -90, 0, 'neutral', mx=6, allyTroops=['compactMilitia']),
        base('court', 'The Web-Court', 0, -130, 'web', mx=12, troops=['spiderling'], noSpawn=True),
    ],
    'script': [
        ev('open', {'start': True},
           {'banner': ['THE WEB COURT', 'The Mire']},
           say('rhyza', 'Light in the reeds. That is not a lantern. That is a lot of very shiny armour.', 'worried'),
           say('gwynir', "Seraphim. They followed us from the road. We hold the causeway or we drown in this.", 'calm'),
           ally('allyRhyza', -6, 130, post=[0, 110]), ally('allyKaede', 6, 130, post=[0, 110]),
           obj('seraph', 'Survive the Seraphim ambush', 'boss:seraphTwin'),
           boss('seraphTwin', -10, 50, [{'troop': 'seraphKnight', 'n': 6, 'x': 0, 'z': 50, 'faction': 'haven'}], tag='seraphA'),
           boss('seraphTwin', 12, 46, tag='seraphB', hpMul=0.8)),
        ev('maura', {'time': 45},
           say('maura', "You're making a terrible racket in my swamp. Come on then. The lantern's lit.", 'calm'),
           ally('allyMaura', -90, 0, post=[-60, 20]), {'setBase': ['lantern', 'compact']}),
        ev('seraphDown', {'tagDead': 'seraphA'}, {'banner': ['One down', 'The other is still in the air']}),
        ev('court', {'all': ['died:seraphA', 'died:seraphB']},
           {'complete': 'seraph'},
           say('nymra', 'Eight eyes watched you fight. Five of them liked it. Come to my court, little witness, and show me the other three.', 'calm'),
           say('gwynir', "She means a trial. If we refuse she'll take the bog road away and we'll walk in circles until we starve.", 'calm'),
           obj('trial', "Pass Nymra's trial", 'boss:nymra'),
           boss('nymra', 0, -120, [{'troop': 'spiderling', 'n': 12, 'x': 0, 'z': -120, 'faction': 'web'}])),
        ev('trialHalf', {'bossHp': ['nymra', 0.35]},
           say('nymra', 'Enough. I have seen what I needed. You will owe me, and you will hate how you pay.', 'calm'),
           {'killTag': 'boss:nymra'}),
        ev('win', {'signal': 'bossDefeated:nymra'}, {'victory': 'The Web-Court lets you pass. For a price.'}, delay=2.5),
    ],
})

# ================================================================ M5
M.append({
    'id': 'm5', 'vol': 1, 'num': 5, 'title': 'Bellfort Under Bloom', 'chapter': 'Vol. I, Ch. 13-18',
    'biome': 'thornwardBloom', 'size': 380, 'art': 'assets/art/vilebloom.jpg',
    'desc': 'Haven comes from the north and the Rot comes from the south. Sere is in the middle. Hold the keep until one of them breaks.',
    'party': {'required': ['kaede'], 'max': 4}, 'unlocks': ['m6'], 'recLv': 9,
    'start': [0, 95], 'startFace': 0.0,
    'defaultTroops': {'haven': ['havenFootman', 'purgationInfantry', 'sunKnight', 'havenArcher'], 'rot': ['bloomWight', 'bloomspawn', 'thornCaster']},
    'paths': [[[0, 160], [0, 100], [0, 35], [0, -60], [0, -160]], [[0, 35], [-110, 20]], [[0, 35], [110, 10]]],
    'walls': [{'id': 'wallW', 'x': -28, 'z': 72, 'w': 36, 'd': 3, 'h': 9}, {'id': 'wallE', 'x': 28, 'z': 72, 'w': 36, 'd': 3, 'h': 9},
              {'id': 'southGate', 'name': 'South Gate', 'x': 0, 'z': 72, 'w': 20, 'd': 3, 'h': 9, 'gate': True, 'open': True}],
    'setpieces': [{'type': 'bell', 'x': -22, 'z': 112}, {'type': 'tower', 'x': 30, 'z': 118, 's': 1}],
    'bases': [
        base('keep', 'Bellfort Keep', 0, 100, 'compact', mx=12, rate=6),
        base('lowerTown', 'Lower Sere', 0, 35, 'compact', mx=8),
        base('millW', 'West Mill', -110, 20, 'compact', mx=6),
        base('northRoad', 'North Road', 0, 160, 'haven', mx=10, rate=11),
        base('bloomField', 'The Bloom', 0, -60, 'rot', mx=14, rate=7),
        base('eastOrchard', 'East Orchard', 110, 10, 'rot', mx=10),
    ],
    'script': [
        ev('open', {'start': True},
           {'banner': ['BELLFORT UNDER BLOOM', 'Bellfort Sere']},
           say('kaede', "Haven on the north road, the Rot in the south fields. And we're the ones standing in between. Wonderful.", 'tense'),
           say('brom', 'Walls are honest stone. They will hold if we hold them.', 'calm'),
           ally('allyRovan', 0, 40, post=[0, 35]), ally('allyGwynir', -100, 20, post=[-110, 20], troop='highlander'), ally('allyRhyza', 10, 95, post=[0, 80]),
           obj('hold', 'Hold Bellfort for five minutes', [0, 100]),
           obj('keepSafe', "Don't lose the keep", 'base:keep', main=False),
           {'hint': 'Both armies hate each other too. Let them fight, and pick off whoever is winning.'}),
        ev('herald', {'time': 60}, officer('rotHerald', 90, -20, faction='rot', troops=10, troop='bloomWight', tag='herald'),
           say('rhyza', 'Something in the orchard is singing. Plants should not sing.', 'worried')),
        ev('deacon', {'time': 120}, officer('havenPriestess', 0, 150, faction='haven', troops=10, troop='purgationInfantry', tag='priestess'),
           say('kaede', "Priestess on the north road. If she gets to the bell she'll ring it for them.", 'tense')),
        ev('vile', {'time': 300},
           {'complete': 'hold'},
           say('kaede', "Haven's pulling back off the north road. They saw what's coming out of the Bloom.", 'tense'),
           {'setBase': ['northRoad', 'compact']},
           say('Vilebloom', 'All this noise. All this grief. Let me grow over it. You will never have to feel any of it again.', 'calm'),
           say('kaede', "Funny. Haven makes the same offer. We're saying no to both of you.", 'angry'),
           boss('vilebloom', 0, -70, [{'troop': 'bloomWight', 'n': 12, 'x': 0, 'z': -70, 'faction': 'rot'}]),
           obj('vile', 'Cut down Vilebloom', 'boss:vilebloom')),
        ev('keepLost', {'baseOwner': ['keep', 'haven']}, {'defeat': 'Bellfort Keep fell.'}),
        ev('keepLost2', {'baseOwner': ['keep', 'rot']}, {'defeat': 'The Rot took Bellfort Keep.'}),
        ev('vileGo', {'bossHp': ['vilebloom', 0.4]},
           say('Vilebloom', "Keep your stones, Bloomblade. The roots are already under them. I'll be waiting underneath.", 'calm'),
           say('kaede', "It's over. For tonight it's over.", 'calm'),
           {'retreatTag': 'boss:vilebloom'}, {'complete': 'vile'}, {'victory': 'Sere still stands. Something is still growing under it.'}),
    ],
})

# ================================================================ M6
M.append({
    'id': 'm6', 'vol': 2, 'num': 6, 'title': 'Gravenchant Underload', 'chapter': 'Vol. II, Ch. 2-3',
    'biome': 'karthan', 'size': 340, 'art': 'assets/art/brom.jpg',
    'desc': "Under Karthan, Haven has built a soul-engine that runs on what people forget. Brom knows how it's put together. That means he knows how to take it apart.",
    'party': {'required': ['brom'], 'max': 3}, 'unlocks': ['m7'], 'recLv': 12,
    'start': [0, 140], 'startFace': math.pi, 'defaultTroops': {'haven': ['havenFootman', 'purgationInfantry', 'measuredRifle']},
    'paths': [[[0, 140], [0, 60], [-80, 0], [0, -60], [80, 0], [0, 60]], [[0, -60], [0, -140]]],
    'walls': [{'id': 'blast', 'name': 'Blast Door', 'x': 0, 'z': -100, 'w': 18, 'd': 4, 'h': 10, 'gate': True, 'open': False}],
    'setpieces': [{'type': 'tower', 'x': -30, 'z': -150, 's': 1.3}, {'type': 'tower', 'x': 30, 'z': -150, 's': 1.3}],
    'bases': [
        base('lift', 'Service Lift', 0, 140, 'compact', mx=6, allyTroops=['karthanGuard']),
        base('conduitW', 'West Conduit', -80, 0, 'haven', mx=10),
        base('conduitE', 'East Conduit', 80, 0, 'haven', mx=10),
        base('hall', 'Pressure Hall', 0, -60, 'haven', mx=12),
        base('engine', 'The Engine', 0, -145, 'haven', mx=8, noSpawn=True),
    ],
    'script': [
        ev('open', {'start': True},
           {'banner': ['GRAVENCHANT UNDERLOAD', 'Beneath Karthan']},
           say('brom', "Two conduits feed the pressure hall. Kill the conduits and the blast door has nothing holding it shut. Honest engineering. Lies are always load-bearing somewhere.", 'calm'),
           say('rhyza', 'I love it when you talk about doors.', 'calm'),
           ally('allyKaede', 6, 130, post=[0, 100]), ally('allyRhyza', -6, 130, post=[0, 100]),
           obj('conduits', 'Shut down both conduits', ['base:conduitW', 'base:conduitE']),
           {'hint': 'Take a base to shut its conduit down.'}),
        ev('w', {'baseOwner': ['conduitW', 'compact']}, say('brom', "West conduit's dead. Listen to it groan.", 'calm')),
        ev('both', {'all': ['baseOwner:conduitW:compact', 'baseOwner:conduitE:compact']},
           {'complete': 'conduits'}, {'openGate': 'blast'},
           say('brom', "There. Door's got no reason to stay closed now.", 'calm'),
           officer('engineFore', 0, -60, faction='haven', troops=10, troop='purgationInfantry', tag='foreman'),
           obj('hall', 'Get through the pressure hall', [0, -120])),
        ev('warden', {'reach': [0, -115, 20]}, {'complete': 'hall'},
           say('Engine Warden', 'Unauthorised maintenance. Please hold still while you are corrected.', 'calm'),
           boss('forgeWarden', 0, -140),
           obj('warden', 'Break the Engine Warden', 'boss:forgeWarden')),
        win('forgeWarden', 'The soul-engine is scrap.', say('brom', "And that's what it always was. Scrap with a sermon.", 'calm')),
    ],
})

# ================================================================ M7
M.append({
    'id': 'm7', 'vol': 2, 'num': 7, 'title': 'The Fanghold Vote', 'chapter': 'Vol. II, Ch. 4-6',
    'biome': 'highlands', 'size': 380, 'art': 'assets/art/rovan.jpg',
    'desc': "The clans vote on whether to follow Vornen into Haven's arms. Rovan has no vote left. He has witnesses, and a greatsword.",
    'party': {'required': ['rovan'], 'max': 3}, 'unlocks': ['m8'], 'recLv': 14,
    'start': [-140, 120], 'startFace': 2.4, 'defaultTroops': {'traitor': ['graveRaider', 'raiderArcher', 'corruptWolf'], 'compact': ['highlander']},
    'paths': [[[-140, 120], [-60, 60], [0, 0], [60, -60], [0, -140]], [[0, 0], [120, 40]], [[0, 0], [-120, -40]]],
    'walls': [], 'setpieces': [{'type': 'tower', 'x': 0, 'z': -150, 's': 1.2}],
    'bases': [
        base('camp', 'Exile Camp', -140, 120, 'compact', mx=6, allyTroops=['highlander']),
        base('clanA', 'Ashmane Hall', -120, -40, 'neutral', mx=8, allyTroops=['highlander']),
        base('clanB', 'Greyfell Hall', 120, 40, 'neutral', mx=8, allyTroops=['highlander']),
        base('stones', 'Voting Stones', 0, 0, 'traitor', mx=12),
        base('fanghold', 'Fanghold', 0, -140, 'traitor', mx=12, rate=8),
    ],
    'script': [
        ev('open', {'start': True},
           {'banner': ['THE FANGHOLD VOTE', 'Fanghold, the Direfen Highlands']},
           say('rovan', "The clans will vote for whoever looks strongest by sundown. So we look strong.", 'calm'),
           say('gwynir', "And honest. I froze what Vornen's men did at the Milestone. When the halls see it, they'll know.", 'calm'),
           ally('allyGwynir', -135, 110, post=[-100, 90], troop='highlander'), ally('allyTess', -145, 110, post=[-100, 100], troop='mothknife'),
           obj('halls', 'Win over both clan halls', ['base:clanA', 'base:clanB']),
           {'hint': "Clear the raiders out of a clan's lands, then walk up to their hall."},
           troops('graveRaider', 10, -110, -30, 'traitor', tag='ashRaiders'), troops('graveRaider', 10, 110, 30, 'traitor', tag='greyRaiders')),
        ev('ashT', {'tagCount': ['ashRaiders', '<=', 0], 'reach': [-120, -40, 25]}, {'setBase': ['clanA', 'compact']}, say('Ashmane Elder', "We saw it. Ashmane stands with the Exile.", 'calm')),
        ev('greyT', {'tagCount': ['greyRaiders', '<=', 0], 'reach': [120, 40, 25]}, {'setBase': ['clanB', 'compact']}, say('Greyfell Elder', "Greyfell won't follow a man who sells graves.", 'calm')),
        ev('halls', {'all': ['baseOwner:clanA:compact', 'baseOwner:clanB:compact']},
           {'complete': 'halls'},
           say('Vornen', "Brother. You were always better at speeches when someone else was bleeding.", 'angry'),
           say('rovan', 'Then come and bleed with me, Vornen.', 'angry'),
           obj('stones', 'Take the Voting Stones', 'base:stones'), {'basePush': ['clanA', 0, 0]}, {'basePush': ['clanB', 0, 0]}),
        ev('duel', {'baseOwner': ['stones', 'compact']},
           {'complete': 'stones'},
           boss('vornen', 0, -120, [{'troop': 'corruptWolf', 'n': 10, 'x': 0, 'z': -120, 'faction': 'traitor'}]),
           obj('vornen', 'Beat Vornen', 'boss:vornen')),
        win('vornen', 'The clans have voted.', say('rovan', "It's done. I don't feel like I won anything.", 'calm'), say('gwynir', "You did. It's just quiet.", 'calm')),
    ],
})

# ================================================================ M8
M.append({
    'id': 'm8', 'vol': 2, 'num': 8, 'title': 'Crown Reef Rising', 'chapter': 'Vol. II, Ch. 7-9',
    'biome': 'slimeSea', 'size': 380, 'art': 'assets/art/orphion.jpg',
    'desc': "Haven is planting an Archive Anchor in Orphion's reef. Elias has stopped pretending he agrees with them.",
    'party': {'required': ['elias'], 'max': 3}, 'unlocks': ['m9'], 'recLv': 16,
    'start': [0, 150], 'startFace': math.pi, 'defaultTroops': {'haven': ['havenFootman', 'archiveWarden', 'sunKnight'], 'compact': ['slimeGuard']},
    'paths': [[[0, 150], [0, 50], [0, -50], [0, -140]], [[0, 50], [-100, 20]], [[0, 50], [100, 20]]],
    'walls': [], 'setpieces': [],
    'bases': [
        base('palace', 'Crown Palace', 0, 145, 'compact', mx=10, allyTroops=['slimeGuard']),
        base('reefW', 'West Reef', -100, 20, 'compact', mx=8, allyTroops=['slimeGuard']),
        base('reefE', 'East Reef', 100, 20, 'compact', mx=8, allyTroops=['slimeGuard']),
        base('beach', 'Landing Beach', 0, -50, 'haven', mx=14, rate=7),
        base('anchor', 'Anchor Site', 0, -140, 'haven', mx=10),
    ],
    'script': [
        ev('open', {'start': True},
           {'banner': ['CROWN REEF RISING', 'The Crown-reef, Slime Sea']},
           say('orphion', "They have planted a SPIKE in my reef! It is sucking out my memories! I had a very good one about a crab!", 'angry'),
           say('elias', "I helped design the anchor. I know where it's weak. I'm sorry it took me this long to say so.", 'calm'),
           ally('allyOrphion', 0, 140, post=[0, 120], troop='slimeGuard'), ally('allyKaede', 8, 140, post=[0, 60]), ally('allyRovan', -8, 140, post=[0, 60]),
           obj('reefs', "Don't lose the reefs", ['base:reefW', 'base:reefE'], main=False),
           obj('beach', 'Take the landing beach', 'base:beach')),
        ev('rush', {'time': 50}, troops('sunKnight', 8, -60, -40, 'haven', goal=[-100, 20]), troops('sunKnight', 8, 60, -40, 'haven', goal=[100, 20]),
           say('elias', 'Sun-knights on both reefs. Pick one, I can hold the other for a minute.', 'calm')),
        ev('beach', {'baseOwner': ['beach', 'compact']}, {'complete': 'beach'},
           say('elias', "There it is. Don't look straight at the light. It feels like being forgiven for something you didn't do.", 'tense'),
           boss('archiveAnchor', 0, -140), obj('anchor', 'Shatter the Archive Anchor', 'boss:archiveAnchor')),
        ev('palace', {'baseOwner': ['palace', 'haven']}, {'defeat': 'The Crown Palace fell.'}),
        win('archiveAnchor', 'The reef remembers.', say('orphion', 'THE CRAB. I remember the crab. Thank you, all of you, thank you.', 'calm')),
    ],
})

# ================================================================ M9
M.append({
    'id': 'm9', 'vol': 2, 'num': 9, 'title': 'Zephyrion Sells a Tomorrow', 'chapter': 'Vol. II, Ch. 10',
    'biome': 'caldera', 'size': 340, 'art': 'assets/art/zephyrion.jpg',
    'desc': 'The caldera is collapsing, and a man in an iridescent coat is selling ways out. Every one of them costs something.',
    'party': {'required': [], 'max': 3}, 'unlocks': ['m10'], 'recLv': 18,
    'start': [0, 130], 'startFace': math.pi, 'defaultTroops': {'unmoored': ['echo']},
    'paths': [[[0, 130], [-60, 40], [60, -40], [0, -130]]],
    'walls': [], 'setpieces': [],
    'bases': [
        base('ledge', 'Ash Ledge', 0, 130, 'compact', mx=6),
        base('vent', 'Sulphur Vent', -60, 40, 'unmoored', mx=10, troops=['echo']),
        base('rim', 'Broken Rim', 60, -40, 'unmoored', mx=10, troops=['echo']),
        base('exit', 'Rim Path', 0, -130, 'unmoored', mx=8, troops=['echo'], noSpawn=True),
    ],
    'script': [
        ev('open', {'start': True},
           {'banner': ['ZEPHYRION SELLS A TOMORROW', 'The Caldera']},
           say('zephyrion', "Lovely day for an eruption. I have three tomorrows in stock. Only one of them has you in it.", 'calm'),
           obj('out', 'Fight your way to the rim path', [0, -125]),
           {'hint': 'The echoes are copies of fights that already happened. They hit just as hard.'}),
        ev('quake', {'time': 40, 'reach': [-60, 40, 40]}, {'banner': ['The ground is giving way', '']},
           troops('echo', 12, 30, 0, 'unmoored')),
        ev('quake2', {'time': 90}, troops('echo', 12, 0, -60, 'unmoored'), {'banner': ['Keep moving', '']}),
        ev('zeph', {'reach': [0, -110, 30]},
           {'complete': 'out'},
           say('zephyrion', "Ah. You picked the tomorrow where you punch me. Bold. Not in stock, but I'll allow it.", 'calm'),
           boss('zephyrion', 0, -125), obj('zeph', 'Make Zephyrion take the deal back', 'boss:zephyrion')),
        win('zephyrion', 'You got out of the caldera with your own tomorrow.',
            say('zephyrion', "Fine, fine. No charge. Do try to stay interesting, I might want to buy you back.", 'calm')),
    ],
})

# ================================================================ M10
M.append({
    'id': 'm10', 'vol': 2, 'num': 10, 'title': 'The Earthfall Lens', 'chapter': 'Vol. II, Ch. 11-18',
    'biome': 'archive', 'size': 400, 'art': 'assets/art/earthfall_radio.jpg',
    'desc': 'The Lens can reach the whole continent at once. If it fires, nobody gets to say no. The alliance hits every anchor at the same time.',
    'party': {'required': ['kaede'], 'max': 4}, 'unlocks': ['m11'], 'recLv': 21,
    'start': [0, 170], 'startFace': math.pi, 'defaultTroops': {'haven': ['havenFootman', 'purgationInfantry', 'archiveWarden', 'sunKnight']},
    'paths': [[[0, 170], [0, 60], [0, -40], [0, -160]], [[0, 60], [-130, 0], [-80, -110]], [[0, 60], [130, 0], [80, -110]]],
    'walls': [{'id': 'lensGate', 'name': 'Lens Gate', 'x': 0, 'z': -100, 'w': 24, 'd': 4, 'h': 12, 'gate': True, 'open': False}],
    'setpieces': [{'type': 'tower', 'x': 0, 'z': -165, 's': 1.6}, {'type': 'tower', 'x': -80, 'z': -110, 's': 1.0}, {'type': 'tower', 'x': 80, 'z': -110, 's': 1.0}],
    'bases': [
        base('camp', 'Alliance Camp', 0, 165, 'compact', mx=10, allyTroops=['mothknife', 'karthanGuard', 'highlander', 'slimeGuard']),
        base('west', 'West Array', -130, 0, 'haven', mx=12),
        base('east', 'East Array', 130, 0, 'haven', mx=12),
        base('court', 'Lens Court', 0, -40, 'haven', mx=14, rate=7),
        base('lens', 'The Lens', 0, -160, 'haven', mx=8, noSpawn=True),
    ],
    'script': [
        ev('open', {'start': True},
           {'banner': ['THE EARTHFALL LENS', 'The Archive Basin']},
           say('kaede', "Every army we have is on this field. West and east anchors at the same time. Nobody stops until the Lens is dark.", 'calm'),
           say('elias', "Back home we'd call this a mass-casualty incident. Here we call it Tuesday. Let's go.", 'calm'),
           ally('allyRovan', -10, 160, post=[-60, 60]), ally('allyGwynir', 10, 160, post=[60, 60], troop='highlander'),
           ally('allyBrom', 0, 150, post=[0, 80], troop='karthanGuard'), ally('allyElias', -5, 150, post=[0, 70]),
           obj('anchors', 'Shatter the west and east anchors', ['anchorW', 'base:west', 'anchorE', 'base:east'])),
        ev('westAnchor', {'reach': [-130, 0, 40]}, {'spawnBoss': {'id': 'archiveAnchor', 'x': -80, 'z': -110, 'tag': 'anchorW', 'hpMul': 0.4}}),
        ev('eastAnchor', {'reach': [130, 0, 40]}, {'spawnBoss': {'id': 'archiveAnchor', 'x': 80, 'z': -110, 'tag': 'anchorE', 'hpMul': 0.4}}),
        ev('both', {'all': ['died:anchorW', 'died:anchorE']},
           {'complete': 'anchors'}, {'openGate': 'lensGate'},
           say('kaede', "Both anchors down. The gate's open. Everyone, to the Lens!", 'shout'),
           {'basePush': ['camp', 0, -40]}, obj('lens', 'Break the Earthfall Lens', [0, -150])),
        ev('prime', {'reach': [0, -130, 30]},
           {'complete': 'lens'},
           boss('lensPrime', 0, -160, [{'troop': 'archiveWarden', 'n': 10, 'x': 0, 'z': -150, 'faction': 'haven'}], hpMul=0.3),
           obj('prime', 'Shatter the Lens Anchor', 'boss:lensPrime')),
        win('lensPrime', 'The Lens is dark.', say('elias', "Everyone breathe. You're all still you. I checked.", 'calm')),
    ],
})

# ================================================================ M11
M.append({
    'id': 'm11', 'vol': 3, 'num': 11, 'title': 'Sunspire Siege', 'chapter': 'Vol. III, Ch. 1-11',
    'biome': 'haven', 'size': 420, 'art': 'assets/art/sunknights.jpg',
    'desc': "Haven's walls have never fallen. The alliance is going to knock on every gate until one of them gives.",
    'party': {'required': [], 'max': 4}, 'unlocks': ['m12'], 'recLv': 24,
    'start': [0, 190], 'startFace': math.pi, 'defaultTroops': {'haven': ['sunKnight', 'purgationInfantry', 'havenArcher', 'measuredRifle', 'seraphKnight']},
    'paths': [[[0, 190], [0, 90], [0, 0], [0, -150]], [[0, 90], [-150, 40]], [[0, 90], [150, 40]]],
    'walls': [{'id': 'wallW', 'x': -70, 'z': 40, 'w': 100, 'd': 4, 'h': 14}, {'id': 'wallE', 'x': 70, 'z': 40, 'w': 100, 'd': 4, 'h': 14},
              {'id': 'sunGate', 'name': 'Sun Gate', 'x': 0, 'z': 40, 'w': 26, 'd': 4, 'h': 14, 'gate': True, 'open': False}],
    'setpieces': [{'type': 'tower', 'x': -40, 'z': 50, 's': 1.4}, {'type': 'tower', 'x': 40, 'z': 50, 's': 1.4}, {'type': 'tower', 'x': 0, 'z': -170, 's': 2.0}],
    'bases': [
        base('siege', 'Siege Lines', 0, 185, 'compact', mx=12, allyTroops=['mothknife', 'karthanGuard', 'highlander', 'slimeGuard']),
        base('westWorks', 'West Gatehouse', -150, 70, 'haven', mx=12),
        base('eastWorks', 'East Gatehouse', 150, 70, 'haven', mx=12),
        base('plaza', 'Sun Plaza', 0, -20, 'haven', mx=14),
        base('spire', 'Sunspire', 0, -150, 'haven', mx=14, rate=7),
    ],
    'script': [
        ev('open', {'start': True},
           {'banner': ['SUNSPIRE SIEGE', 'Haven']},
           say('brom', "The Sun Gate's winches sit in the two gatehouses. Take both and the gate falls on its own weight.", 'calm'),
           say('rhyza', "And if it doesn't, I'll name the gate and burn it.", 'angry'),
           ally('allyBrom', 0, 175, post=[0, 120], troop='karthanGuard'), ally('allyRhyza', 10, 175, post=[0, 110]),
           ally('allyRovan', -10, 175, post=[-100, 90]), ally('allyGwynir', 15, 175, post=[100, 90], troop='highlander'), ally('allyTess', -15, 175, post=[0, 150], troop='mothknifeXbow'),
           obj('gatehouses', 'Take both gatehouses', ['base:westWorks', 'base:eastWorks'])),
        ev('gh', {'all': ['baseOwner:westWorks:compact', 'baseOwner:eastWorks:compact']},
           {'complete': 'gatehouses'}, {'openGate': 'sunGate'},
           say('Valerius', 'Then come inside, Bloomblade. I have been waiting to finish our conversation.', 'angry'),
           obj('plaza', 'Take the Sun Plaza', 'base:plaza'), {'basePush': ['siege', 0, -20]}),
        ev('val', {'reach': [0, -10, 40]}, boss('valerius', 0, -30, [{'troop': 'sunKnight', 'n': 10, 'x': 0, 'z': -30, 'faction': 'haven'}], hpMul=1.6),
           obj('valerius', 'Defeat Valerius', 'boss:valerius')),
        ev('paragons', {'signal': 'bossDefeated:valerius'},
           {'complete': 'valerius'},
           say('kaede', 'The spire. Paragons at the door. This is the last wall.', 'tense'),
           boss('paragon', -10, -140, tag='paragonA'), boss('paragon', 10, -140, tag='paragonB'),
           obj('paragons', 'Defeat the Sun-knight Paragons', [0, -140])),
        ev('win', {'all': ['died:paragonA', 'died:paragonB']}, {'victory': 'The Sunspire is open.'}, delay=2.5),
    ],
})

# ================================================================ M12
M.append({
    'id': 'm12', 'vol': 3, 'num': 12, 'title': 'Aureon Unblinking', 'chapter': 'Vol. III, Ch. 12-17',
    'biome': 'archive', 'size': 360, 'art': 'assets/art/aureon.jpg',
    'desc': 'At the bottom of the Archive, everything Haven ever took is waiting. So is Aureon.',
    'party': {'required': ['kaede'], 'max': 3}, 'unlocks': [], 'recLv': 28,
    'start': [0, 150], 'startFace': math.pi, 'defaultTroops': {'haven': ['archiveWarden', 'seraphKnight', 'sunKnight'], 'veil': ['revenant']},
    'paths': [[[0, 150], [0, 50], [0, -40], [0, -130]]],
    'walls': [], 'setpieces': [{'type': 'bell', 'x': 0, 'z': 40}],
    'bases': [
        base('descent', 'The Descent', 0, 145, 'compact', mx=6),
        base('stacks', 'Memory Stacks', 0, 40, 'haven', mx=14, rate=7),
        base('choir', 'The Choir Below', 0, -130, 'haven', mx=8, noSpawn=True),
    ],
    'script': [
        ev('open', {'start': True},
           {'banner': ['AUREON UNBLINKING', 'The Choir Below']},
           say('kaede', "Every name they ever took is down here. Let's give them back.", 'calm'),
           say('gwynir', "I'll remember all of it. Every one of them. That's my part.", 'calm'),
           ally('allyGwynir', -8, 145, post=[0, 100], troop='highlander'), ally('allyRovan', 8, 145, post=[0, 100]),
           obj('stacks', 'Break through the Memory Stacks', 'base:stacks')),
        ev('stacks', {'baseOwner': ['stacks', 'compact']},
           {'complete': 'stacks'},
           say('Aureon', 'Child. I have watched every one of you suffer. I only ever wanted it to stop.', 'calm'),
           say('kaede', "I know. That's what makes you dangerous.", 'calm'),
           boss('aureon', 0, -120), obj('aureon', 'Defeat Aureon', 'boss:aureon')),
        ev('still', {'bossHp': ['aureon', 0.66]},
           say('Aureon', 'Be still.', 'calm'),
           say('kaede', 'No.', 'angry'),
           {'hint': 'Oath Cut breaks Stillness. Anyone can dodge through the rings.'}),
        ev('choir', {'bossHp': ['aureon', 0.33]},
           {'banner': ['THE CHOIR BELOW', 'The dead remember you']},
           say('maura', "Every debt comes due, angel. Here are your creditors.", 'calm'),
           troops('revenant', 16, 0, 60, 'compact', goal=[0, -110], force=True),
           say('kaede', "...They're fighting with us.", 'calm')),
        win('aureon', 'The road remains.', say('kaede', 'We get to keep all of it. The good parts and the rest.', 'calm')),
    ],
})


def clean(o):
    if isinstance(o, str):
        assert '—' not in o and '–' not in o, o
        return o
    if isinstance(o, list):
        return [clean(x) for x in o]
    if isinstance(o, dict):
        return {k: clean(v) for k, v in o.items()}
    return o


exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'campaign_more.py')).read())
json.dump({'MISSIONS': clean(M), 'ORDER': ORDER, 'VOLUMES': VOLUMES}, open(OUT, 'w'), indent=1)
print('wrote', len(M), 'missions to', OUT)
