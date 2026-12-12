#!/usr/bin/env python3
"""Write godot/data/story.json: the prologue, every mission's intro and outro, and the mid-battle scenes.

A scene is a list of commands run by godot/scripts/ui/cutscene.gd. Mission intros are named <id>_in and outros
<id>_out; the game picks them up by name. Writing rule: it has to read like a person wrote it. No em or en dashes.
Run: python tools/make_story.py
"""
import json, os, math

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'godot', 'data', 'story.json')
camp = json.load(open(os.path.join(ROOT, 'godot', 'data', 'campaign.json')))['MISSIONS']
proto = json.load(open(os.path.join(ROOT, 'godot', 'data', 'missions.json')))['MISSIONS']
MIS = {m['id']: m for m in proto + camp}
S = {}


def fwd(mid, d, side=0.0):
    m = MIS[mid]
    f = float(m.get('startFace', 0.0))
    x, z = m['start']
    return [round(x + math.sin(f) * d + math.cos(f) * side, 1), round(z + math.cos(f) * d - math.sin(f) * side, 1)]

def bg(art, dur=10, z=(1.0, 1.12), pan=(0.0, 0.0)):
    return {'bg': 'assets/art/%s.jpg' % art, 'zoom': list(z), 'pan': list(pan), 'dur': dur}

def title(t, sub='', dur=3.2):
    return {'title': t, 'sub': sub, 'dur': dur}

def nar(t):
    return {'narrate': t}

def say(who, text, mood='calm'):
    return {'say': [who, text, mood]}

def cam(dist=3.4, h=1.6, yaw=0.5, orbit=18, dur=12, lookH=1.25, hold=False):
    c = {'camOn': 'player', 'dist': dist, 'h': h, 'yaw': yaw, 'orbit': orbit, 'dur': dur, 'lookH': lookH}
    if hold:
        c['hold'] = True
    return c

def anim(clip, tag='player'):
    return {'anim': [tag, clip]}

def walk(mid, d, style='walk_calm', side=0.0):
    p = fwd(mid, d, side)
    return {'walk': ['player', p[0], p[1], style]}

def wait(t):
    return {'wait': t}

OFF = {'bgOff': True}


def intro(mid, art, head, sub, narration, lines, act=('talk', 'arms_folded', 'no', 'yes'), stride=6):
    """Painting and narration first, then down onto the field with the hero walking in and talking."""
    sc = [{'music': 'story'}, {'fade': 'in'}, bg(art), title(head, sub)]
    sc += [nar(n) for n in narration]
    sc += [{'music': 'explore'}, OFF, cam(dist=5.0, h=2.2, yaw=2.6, orbit=40, dur=16, lookH=1.2), walk(mid, stride), wait(1.2),
           cam(dist=3.0, h=1.65, yaw=0.45, orbit=14, dur=14, lookH=1.35)]
    for i, (who, text, mood) in enumerate(lines):
        sc.append(anim(act[i % len(act)]))
        sc.append(say(who, text, mood))
    sc.append(anim('sword_combo'))
    sc.append(wait(1.0))
    S[mid + '_in'] = sc

def outro(mid, lines, art=None, narration=(), act=('yes', 'talk', 'arms_folded')):
    sc = [{'music': 'story'}, cam(dist=3.6, h=1.8, yaw=0.9, orbit=30, dur=14, lookH=1.3), anim('call_out'), wait(1.0)]
    for i, (who, text, mood) in enumerate(lines):
        sc.append(anim(act[i % len(act)]))
        sc.append(say(who, text, mood))
    if art or narration:
        sc.append(bg(art or 'map_nareth', dur=12))
        for n in narration:
            sc.append(bg(n['bg'], dur=14) if isinstance(n, dict) else nar(n))
        sc.append(OFF)
    S[mid + '_out'] = sc


# ================================================================ PROLOGUE (played before the first mission)
PROLOGUE = [
    {'music': 'story'},
    {'fade': 'in'},
    bg('map_nareth', dur=26, z=(1.25, 1.0), pan=(0.04, -0.03)),
    title('SPIRITVEIL', 'Volume I: Petals at the Broken Gate', 4.0),
    nar("Under the world of Nareth there is a thin place called the Spiritveil. The dead go there. So do their memories, their grudges, their unfinished business."),
    nar("Three laws hold it together, and every child in the Thornward March can say them. Nothing crosses unchanged. A vow opens what strength cannot. The dead remember the living."),
    nar("For nine hundred years the Radiant Synod of Haven has guarded the Veil from its white city on the Sunspire. Their angel, Aureon, never closes his eyes. People call him the Unblinking Saint."),
    nar("Haven says it keeps the dead safe in the Luminous Archive. Haven says a lot of things."),
    bg('sunknights', dur=12, z=(1.05, 1.15)),
    nar("Lately the storms have been getting worse. Veilstorms tear open over the grave-hills and the dead walk out of them. Haven's answer is more tithes, more Saints, and more people who come home from the Archive smiling and empty."),
    bg('kaede', dur=14, z=(1.0, 1.1), pan=(0.0, -0.02)),
    nar("Kaede Vale guards the old fort at Bellfort of Sere. She swore the Petal Oath when she was young: I vow to cut the bindings. I vow to free the path."),
    nar("Her mother vanished helping people get out of Haven's heaven. Kaede still wears her pink ribbons. She tells people it's for luck."),
    say('kaede', "It isn't for luck. It's so somebody remembers what she looked like.", 'calm'),
    bg('p_storm', dur=14, z=(1.0, 1.12)),
    nar("Tonight the sky over Sere has gone white."),
    OFF,
]


# ================================================================ VOLUME I
intro('m1', 'p_storm', 'White Splinter', 'Bellfort of Sere',
      ["The storm came down over the grave-hills without any thunder at all. Just light, and then the dead."],
      [('Gerrick', "Ward-guard! The south gate! They're coming out of the hills, the whole slope is moving!", 'worried'),
       ('kaede', "Get the families into the keep, Gerrick. Ring the bell if you have to. I'll hold the gate.", 'tense'),
       ('Gerrick', "On your own?", 'worried'),
       ('kaede', "Not for long, I hope.", 'calm')])
S['m1_in'] = PROLOGUE + S['m1_in']
outro('m1', [('kaede', "That's the last of them. For now.", 'calm'),
             ('rovan', "You fight like someone who's been doing this alone for too long.", 'calm'),
             ('kaede', "And you are?", 'calm'),
             ('rovan', "Rovan Direfang. Exiled. Hungry. And the storm isn't finished with this place.", 'calm')])

intro('v1bell', 'kaede', 'The Bell That Remembers', 'Bellfort of Sere, three days later',
      ["Three days on, Sere was a ruin with its gate hanging off one hinge and spirit-grass glowing in the cracks.",
       "Somebody had already moved in. She smelled of smoke and she was stacking the dead like firewood."],
      [('rhyza', "You're staring. I'm not robbing them. Dead men don't need their boots and I don't need the lecture.", 'calm'),
       ('kaede', "You're a Purgator. I can see the sigils.", 'tense'),
       ('rhyza', "Was a Purgator. Now I'm just a woman with a match. Rhyza. And you're the Bloomblade, so we can skip the bit where we pretend not to know each other.", 'calm'),
       ('kaede', "The dead won't lie down. Something in that tower keeps calling them.", 'calm'),
       ('rhyza', "That something is a bell. And Haven wants it quiet very badly. Which makes me want it loud.", 'calm')])
outro('v1bell', [('rhyza', "Huh. It actually worked. They're lying down.", 'calm'),
                 ('kaede', "The bellringer said it rings so the dead know they were counted. I think that's all they wanted.", 'calm'),
                 ('rhyza', "Must be nice. I've never been counted for anything good.", 'calm')],
      art='p_bell',
      narration=["The bell rang until dawn. One by one the dead of Sere lay down in the spirit-grass, and this time they stayed."])

intro('m2', 'rovan', 'Direfang at the Milestone', 'The Direfen Highlands',
      ["Rovan Direfang was thrown out of the Highlands for refusing to let Haven dig up his ancestors. His cousin Vornen took the hall and the mines with it.",
       "Now the grave-iron of the Fanghold Cairns is being sold off by the cartload."],
      [('rovan', "Hrafn, Skoll, Hati. Stay close. They're not pets, Bloomblade, so don't try to scratch their ears.", 'calm'),
       ('kaede', "I wasn't going to.", 'calm'),
       ('rovan', "Everyone does. The wolves are witnesses. They remember every promise my clan ever broke.", 'calm'),
       ('kaede', "And the caravan?", 'calm'),
       ('rovan', "The caravan is my grandfather's bones melted into ingots. I want it back.", 'angry')])
outro('m2', [('rovan', "He'll know it was me. Good. Let Vornen lose some sleep.", 'calm'),
             ('gwynir', "You must be the exile. I was told you'd be taller.", 'calm'),
             ('rovan', "And who are you supposed to be?", 'calm'),
             ('gwynir', "Gwynir Sablehorn. Winter Witness. I'm here because a lot of people are about to forget things they shouldn't.", 'calm')])

intro('v1witness', 'p_oakhaven', 'Winter Witness', 'Oakhaven',
      ["Oakhaven was still standing. Its people weren't, not really. Haven's tithe-men had been through and taken their reasons.",
       "Old Harl the cooper sat in the mud all day and couldn't say why he'd ever made barrels."],
      [('maura', "I look at them and see empty jars. Somebody's been unscrewing the lids.", 'calm'),
       ('gwynir', "It's worse at night. The cold tells me. Something comes and writes down whatever they have left.", 'calm'),
       ('maura', "You talk like the Reach. All ice and footnotes.", 'calm'),
       ('gwynir', "Mossbit says your crocodile is looking at him.", 'calm'),
       ('maura', "Choirboy looks at everybody, love. It's how he says hello.", 'calm')])
outro('v1witness', [('gwynir', "It was keeping a ledger. Names, and what each one cared about most.", 'calm'),
                    ('maura', "Then those names are going in my book instead. They're safer with a witch.", 'calm'),
                    ('gwynir', "I'll go with them. Whoever's collecting this, I want to see where it ends up.", 'calm')])

intro('m3', 'gwynir', 'The Road Tax of Saints', 'The Pilgrim Road',
      ["Haven had built a toll on the Pilgrim Road. You could pay it in coin, or in memories. Most people had no coin."],
      [('kaede', "Thirty-six refugees. I've invoked the Frontier Defense Act. As of now they're my escort.", 'calm'),
       ('rovan', "And the Act says?", 'calm'),
       ('kaede', "That a ward-guard can requisition anyone she likes for the defence of the road. It doesn't say I have to give them back.", 'calm'),
       ('gwynir', "That's a very creative reading.", 'calm'),
       ('kaede', "I had a good teacher. She lied to Saints for a living.", 'calm')])
outro('m3', [('kaede', "They remember their kids. All of them. Count again if you don't believe me.", 'calm'),
             ('gwynir', "Elian looked at you like you'd hit him.", 'calm'),
             ('kaede', "I think he really believes it's mercy. That's what scares me about him.", 'calm')])

intro('v1teeth', 'mothknives', 'A Contract with Teeth', 'The Oresunder River',
      ["The bridge over the Oresunder had three arches left and none of them touched the far side. The river was grey and cold and full of faces.",
       "On the far bank, under a banner of a moth on a serrated blade, someone had set up a table made from an old door."],
      [('rovan', "Mercenaries. We don't need them.", 'calm'),
       ('kaede', "We need the ferry. They have the ferry.", 'calm'),
       ('pip', "Ooh. That armour. Good for stopping spears. Bad for formal dinners. Six out of ten.", 'calm'),
       ('rovan', "Did that goblin just appraise me?", 'angry'),
       ('pip', "Appraisal is an art. Evaluation is maths. I did both.", 'calm')])
outro('v1teeth', [('tess', "Right. Tess Rooke, Mothknife Company. That was the toll. The favour comes later.", 'calm'),
                  ('kaede', "What kind of favour?", 'calm'),
                  ('tess', "The kind with teeth. Don't worry, sweetheart, we always read the fine print.", 'calm')])

intro('v1arches', 'mothknives', 'Seven Arches and One Lie', 'The Sable Republic',
      ["The Seven-Arch Exchange is a city built on arguments. Every arch was put up in a different century by people who didn't trust the last lot.",
       "Under the Fourth Arch, behind a dye-works and a fake merchant house, Haven keeps names."],
      [('Vesper-light', "Names are the only currency that doesn't spend, Bloomblade. Haven has three hundred of mine. Well. Of mine and other people's.", 'calm'),
       ('kaede', "Fighting inside the Exchange is an act of war.", 'calm'),
       ('rhyza', "Only if somebody can prove who started it. I've done this before. Badly, but I've done it.", 'calm'),
       ('tess', "Hoods up. The Peace-Keepers are paid by the hour and they hate overtime.", 'calm')])
outro('v1arches', [('Vesper-light', "My middle name was Anselm. Isn't that terrible? I love it.", 'calm'),
                   ('rhyza', "There were ledgers in there with my handwriting in them, Kaede. From before.", 'worried'),
                   ('kaede', "Then we take them with us. And one day you get to read them out loud.", 'calm')])

intro('v1lantern', 'maura', 'Maura of the Third Lantern', 'The Mire of Vey',
      ["The Mire of Vey breathes out fog in the morning and breathes it back in at night. Locals say if you see the first lantern, turn back.",
       "If you see the third, Maura Mournreed is taking visitors."],
      [('maura', "Don't go by Mournreed anymore. Too much paperwork. Just Maura.", 'calm'),
       ('rovan', "We need what's in the Drowned Archive.", 'calm'),
       ('maura', "Everybody needs what's in the Drowned Archive. That's why it's drowned. There's a Saint poking about down there with a censer the size of my head.", 'calm'),
       ('pip', "Is the crocodile wearing a bell?", 'worried'),
       ('maura', "Choirboy likes to be heard coming. It's polite.", 'calm')])
outro('v1lantern', [('maura', "He's glowing, isn't he. He ate the whole censer.", 'calm'),
                    ('pip', "He's burping lavender!", 'calm'),
                    ('maura', "Well, he'll be easy to find in the dark. Come on. My sister wants to meet the girl with the ribbons.", 'calm')])

intro('m4', 'nymra', 'The Web Court', 'The Mire of Vey',
      ["Under the First Breath, a willow wide enough to hold up the sky, a silk chute drops into a city hanging over nothing.",
       "The Web-Court of Queen Nymra Vesper trades in Last Words. She has been watching the party since Sere."],
      [('gwynir', "Something followed us down the causeway. Something very bright.", 'worried'),
       ('rhyza', "Seraphim. Haven doesn't send those for refugees. They're here for us.", 'tense'),
       ('gwynir', "Then we hold the causeway, and hope the spiders hate them more than they hate us.", 'calm')])
outro('m4', [('nymra', "Eight futures, little witness. In most of them you burn. Carry my egg through the war and place it where the new world starts.", 'calm'),
             ('kaede', "And if we don't?", 'calm'),
             ('nymra', "Then my lens blinds you, and the Mire keeps your souls. I'm told it's very peaceful.", 'calm'),
             ('rhyza', "Fine. I'll carry the damn thing myself.", 'angry')])

intro('v1ember', 'p_ember', 'Emberveil Unmasked', 'The Purgation Road',
      ["Rhyza Emberveil used to load Archive-vessels onto wagons. She knows what's in them. Mothers' voices, children's songs, the last thing someone thought before the light took it.",
       "One night she took a village apart for Haven because they told her it was sick. It wasn't. She has been paying for it ever since. She calls it her Ember Debt."],
      [('rhyza', "Three wagons. Four squads. One gold carriage with a Saint in it.", 'calm'),
       ('rhyza', "I'm not asking anyone to come. I'm not asking anyone for anything. I just want to watch it burn.", 'angry')],
      act=('arms_folded', 'cast'))
outro('v1ember', [('kaede', "You could have died.", 'worried'),
                  ('rhyza', "I've been dead for years, Bloomblade. Tonight I just felt a bit more alive about it.", 'calm'),
                  ('kaede', "Next time, tell me first.", 'calm'),
                  ('rhyza', "Next time? Careful. That sounds like you're planning on keeping me.", 'calm')])

intro('m5', 'vilebloom', 'Bellfort Under Bloom', 'The Thornward March',
      ["The air in the Thornward March turned sweet and wet. The grave-hills grew a magenta moss that throbbed like a heartbeat.",
       "Vilebloom, the Thorned Saint, was planting her garden. Bellfort of Sere was the first thing in her way."],
      [('rovan', "If we lose the keep, we lose the region. The keep first.", 'calm'),
       ('kaede', "The people are in the streets, Rovan. We didn't come back to save a pile of stones for Haven's tax men.", 'angry'),
       ('rhyza', "Spoken like a true Bloomblade. All heart, no head. ...She's right, though.", 'calm'),
       ('gwynir', "The ground is listening. Whatever you decide, decide quietly.", 'calm')])
outro('m5', [('rhyza', "You okay, Vale?", 'calm'),
             ('kaede', "I've been better. You?", 'calm'),
             ('rhyza', "I've been worse. She's not finished. That wasn't a siege, Kaede. It was a planting.", 'calm')])

intro('v1roots', 'vilebloom', 'The Saint in the Roots', 'Beneath the Chapel',
      ["The altar of Bellfort's chapel was solid gold and shaped like a rising sun. Haven never did like to waste a good look on just one purpose.",
       "Kaede put her hand on it and said the second law out loud, and it opened."],
      [('kaede', "A vow opens what strength cannot.", 'calm'),
       ('rhyza', "I've always wanted to see the plumbing of a miracle. Shall we?", 'calm'),
       ('gwynir', "Soul-mass. They're moving it in bulk. This isn't a node. It's a refinery.", 'worried'),
       ('kaede', "Then we shut it down.", 'calm')],
      act=('cast', 'talk', 'no'))
S['v1roots_mother'] = [
    {'music': 'story'},
    cam(dist=2.6, h=1.5, yaw=0.2, orbit=10, dur=16, lookH=1.2), anim('interact'),
    bg('p_mother', dur=40, z=(1.0, 1.14), pan=(0.02, 0.0)),
    nar("On the courier's desk there is a ledger in handwriting Kaede knows from the back of her only photograph. Next to it, a brass box with glowing glass tubes, tied with a pink ribbon."),
    nar("The label says: For Kaede. When the gate finally breaks."),
    anim('kneel'),
    say('Aina Vale', "This is Aina Vale. Resistance courier seven oh four. If you're hearing this, Bellfort has fallen, and the staging has ended.", 'calm'),
    say('Aina Vale', "Kaede, my love, I'm so sorry for the lie. You were never a ward-guard's daughter. You weren't born in the March.", 'worried'),
    say('Aina Vale', "We found you in a breach near the radio towers. A Petal-marked child from the other side. The Synod wanted you for the Archive, so we built you a whole life to hide in.", 'worried'),
    say('Aina Vale', "Live, Kaede. Don't be a tool. Don't be a martyr. Just... live.", 'calm'),
    wait(1.0),
    OFF,
    say('rhyza', "Kaede. Look at me. The script just ran out of pages and the stage is on fire. Choose who you are right now.", 'tense'),
    anim('get_up'),
    say('kaede', "...Tess. Read me the contract for this fort.", 'calm'),
    say('tess', "Protect the integrity of the fort's core assets until they can be safely decommissioned.", 'calm'),
    say('kaede', "Then I think it's time we negotiated a breach of contract.", 'angry'),
]
outro('v1roots', [('kaede', "I vowed to remember them. They aren't fuel. They're people.", 'calm'),
                  ('maura', "You've gone and made yourself a landmark, dearie. The dead will be looking for you now.", 'calm'),
                  ('rhyza', "And Haven will be looking for the girl who knows where their plumbing is.", 'calm'),
                  ('kaede', "Good. Let them look.", 'calm')],
      art='p_engine',
      narration=["The rings stopped turning. Thousands of small lights went up through the broken roof of Bellfort, and for a moment the whole March smelled of rain and old books."])

intro('v1road', 'p_road', 'The Road Remains', 'The Thornward March',
      ["Bellfort was gone. What was left of it smelled of smoke and lilies. Behind the survivors, Haven. In front of them, a Veilstorm full of the dead.",
       "Somewhere in the storm, the dead had been waiting a long time for somebody to talk to."],
      [('Child', "Is it going to hurt?", 'worried'),
       ('gwynir', "It'll be loud. Loud isn't the same as hurt. Hold Mossbit, he's warm.", 'calm'),
       ('kaede', "Tess, get everyone ready to move. We're going through.", 'calm'),
       ('tess', "That's suicide.", 'worried'),
       ('kaede', "It's a road. We're the Waykeepers. We carry the names of the dead and the hopes of the living.", 'calm')])
outro('v1road', [('Child', "Is this heaven?", 'calm'),
                 ('kaede', "No, little one. This is the road.", 'calm')],
      art='earthfall_radio',
      narration=["Somewhere far away, on the other side, a radio crackled in a room nobody in Nareth had ever seen.",
                 "Frequency check. We're tracking a resonance spike in the Thornward sector. The signal is stabilising. Kaede Vale. Repeat. Kaede Vale.",
                 "End of Volume One."])

# ================================================================ VOLUME II
intro('v2compact', 'p_compact', 'The Free Roads Compact', 'Volume II: Crown of the Mirror Tide',
      ["Bellfort's ruins became a city of grey canvas. Four thousand people with nowhere else to go, and every one of them with an opinion about salt.",
       "Kaede wasn't a ward-guard any more. She was something new, and nobody had a word for it yet."],
      [('rovan', "Until there's a law, there's only leverage.", 'calm'),
       ('kaede', "Then we write one. Tonight.", 'calm'),
       ('rhyza', "A contract is better than a miracle. Miracles come from Haven.", 'calm'),
       ('brom', "And while you write it, my southern curtain wall is going to fall down. I've got rusty nails and a crew who think a plumb-line is a fruit.", 'angry')])
outro('v2compact', [('kaede', "Four thousand signatures. We're a people now. On paper.", 'calm'),
                    ('rovan', "Paper is how it starts. Ask any empire.", 'calm'),
                    ('brom', "Grand. Now somebody come and look at this mine report from Karthan. It's not right. Nothing about it is right.", 'worried')])

intro('m6', 'brom', 'Gravenchant Underload', 'The Karthan City-Leagues',
      ["The iron forests of Karthan don't rust. They bleed. The needle-trees weep a sap that smells of pennies and ozone.",
       "Brom Gravenchant was a judge in Karthan once. He came home to find the mines were no longer digging ore. They were digging the Choir."],
      [('brom', "Look at that bridge. It's not holding itself up. It's being bullied into the air by a miracle.", 'angry'),
       ('kaede', "Elias is here. The paramedic.", 'calm'),
       ('brom', "With a clipboard. He says the workers are contributing. He didn't say they were the fuel.", 'angry'),
       ('rhyza', "He might not know.", 'calm'),
       ('brom', "Then we'll show him. With the regulator gear, a Writ of Fundamental Breach, and if that fails, a hammer.", 'calm')])
outro('m6', [('brom', "Silent. Hear that? That's a mountain that's stopped screaming.", 'calm'),
             ('elias', "I thought I was saving them. I swear I did.", 'worried'),
             ('kaede', "Save them later. Right now, start by not lying to yourself.", 'calm')])

intro('m7', 'rovan', 'The Fanghold Vote', 'The Fanghold Cairns',
      ["The Lichen-Glass Bridge hangs four hundred feet over the Wolfwood. Rovan took the high road because the low road was all Haven checkpoints.",
       "At the Fanghold Cairns, the clans were going to vote. Haven had brought bread. Rovan had brought witnesses."],
      [('rhyza', "I like my air with more oxygen and less verticality.", 'calm'),
       ('rovan', "If we arrive asking permission, the Sunspire's already won.", 'calm'),
       ('brom', "Look at those tailings. Haven calls it divine progress. I call it bad masonry and worse ethics.", 'angry'),
       ('rovan', "Vornen's waiting at the stones. He'll want to make it personal. Let him.", 'calm')])
outro('m7', [('Clan elder', "You called the witnesses. Be our king, Rovan. Lead us to the Sunspire.", 'calm'),
             ('rovan', "No. A king is just another extraction engine. You don't need a king. You need a Compact.", 'calm'),
             ('rhyza', "You rejected a kingdom.", 'calm'),
             ('rovan', "I rejected a prison. Different thing. Worse food.", 'calm')],
      art='p_fanghold',
      narration=["The wolves stayed until the last clan had spoken. Nobody in the Fanghold had seen the whole pack in a hundred years."])

intro('v2terms', 'mothknives', 'Mothknife Terms of Survival', 'The Seven-Arch Exchange',
      ["In the Golden Quill tavern, Tess Rooke was reading the biggest contract her company had ever been offered. It was thick enough to stop a crossbow bolt.",
       "Outside, a Synod procession was coming down the Exchange with cages on its carts."],
      [('milt', "It's too much paper, Tess. Any contract this thick is hiding a clause where we die in some very inconvenient way.", 'worried'),
       ('tess', "There's a clause giving us exclusive rights to any buttons found in the ruins of the Old Gate.", 'calm'),
       ('milt', "That's Pip's doing.", 'calm'),
       ('rhyza', "Tess. Look out of the window. They're hauling people.", 'angry')])
outro('v2terms', [('tess', "Section four, paragraph twelve. Signed.", 'calm'),
                  ('pip', "And the button clause?", 'calm'),
                  ('tess', "And the button clause, Pip.", 'calm'),
                  ('rhyza', "Elias was on the balcony the whole time. Watching. He didn't stop them, and he didn't stop us.", 'calm')])

intro('m8', 'orphion', 'Crown Reef Rising', 'The Slime Sea',
      ["The Slime Sea doesn't ripple. It pulses. Honey-thick currents carry the whispers of the dead all the way to the Crown-reef.",
       "The party crossed it on a stolen ferry, with a defrocked Saint sitting at the back."],
      [('brom', "This ferry has less structural dignity than an oversized sneeze.", 'angry'),
       ('kaede', "Does it float, Brom?", 'calm'),
       ('brom', "Technically.", 'calm'),
       ('elias', "Where I come from we had stories about places like this. Liminal spaces. Philly had a few.", 'calm'),
       ('rhyza', "Nobody knows what a Philly is, Elias.", 'calm')])
outro('m8', [('orphion', "You survived the Reservoir. Most people try to keep their memories to themselves and the pressure breaks them.", 'calm'),
             ('kaede', "That was intrusive.", 'calm'),
             ('orphion', "That was honest. Now we negotiate. I hope you like clauses.", 'calm')])

intro('v2tide', 'orphion', 'The Mirror Tide Contract', 'The Crown-reef',
      ["The Lobby of Liquid Litigation served refreshments that tasted like a rainy Tuesday in a bakery.",
       "Orphion IX, Sovereign of the Mirror Tide, Keeper of the Unspoken Currents, He Who Does Not Need to Blink, wanted a treaty. A very long one."],
      [('orphion', "Each of you will place one significant memory into a jar. It's a simple procedure.", 'calm'),
       ('rhyza', "Kill me now.", 'angry'),
       ('kaede', "Patience, Rhyza. This is how wars are won.", 'calm'),
       ('elias', "Something's wrong with the light in here. That's Archive light. I'd know it anywhere.", 'worried')])
outro('v2tide', [('orphion', "We recognise you, Bloomblade. Not as a beggar. As a peer.", 'calm'),
                 ('kaede', "Partners.", 'calm'),
                 ('elias', "The Sanctifier was using my formulas. My dosages. I wrote that.", 'worried'),
                 ('rhyza', "Then write something better.", 'calm')])

intro('m9', 'zephyrion', 'Zephyrion Sells a Tomorrow', 'The Caldera Road',
      ["Three days of clean grain. A bridge held by tithe-guards. A Mire that was flooding. They needed a miracle, or at least a very good lie.",
       "A man in an iridescent coat was already sitting on their crates."],
      [('zephyrion', "Miracles are expensive. Lies are just tomorrows that haven't happened yet.", 'calm'),
       ('kaede', "How long have you been sitting there?", 'tense'),
       ('zephyrion', "Long enough to know your grain is mouldy and your options are uninspired. I have a map of the futures where you win. Four of them.", 'calm'),
       ('rovan', "And the price?", 'calm'),
       ('zephyrion', "I want you to see what the perfect plan costs.", 'calm')])
outro('m9', [('zephyrion', "Every mercy has a price in geography. You saved the boy. The easy road is gone.", 'calm'),
             ('kaede', "Then it's a contract, and you're paying your end of it.", 'calm'),
             ('rhyza', "He's not an ally, Kaede. He's a shepherd.", 'calm')])

intro('v2doors', 'sunknights', 'A War of Open Doors', 'The Sable Republic',
      ["Haven's miracles didn't come with trumpets this time. They came with the smell of baking bread and a mile of wagons full of grain and clean water.",
       "Oakhaven had already signed. Nobody had fired a shot."],
      [('elias', "It's not a blessing, ma'am. It's a contract.", 'calm'),
       ('kaede', "Elias is good at what he does. That's the problem.", 'calm'),
       ('rovan', "Bread and a contract to a starving man isn't a choice. It's coercion with a nice smell.", 'calm'),
       ('brom', "The Old Road's south-bank supports are held up by habit and nothing else.", 'worried')])
outro('v2doors', [('tess', "Head count's good. Mostly. Edda's still humming the dirge.", 'calm'),
                  ('edda', "It's good for the nerves.", 'calm'),
                  ('kaede', "Nymra's lens is getting heavier. I think she wants me to use it.", 'worried')])

intro('v2summit', 'vilebloom', 'Vilebloom in the Citadel', 'The Peace Summit',
      ["Kaede looked into Nymra's eightfold lens to find out who would betray them. It showed her eight futures. In the eighth, she saw the end, and they had invited it in.",
       "The pavilion stood between Bellfort's ruins and the grave-hills. Neutral ground, they called it."],
      [('gwynir', "When you look into eight futures, you leave yourself behind in the ninth. Be careful, Kaede.", 'worried'),
       ('brom', "No coal, no iron, and this pavilion is a stress test waiting to happen.", 'angry'),
       ('elias', "What I'm offering is the end of the long night. Just listen.", 'calm'),
       ('rhyza', "I'd rather die screaming than live in your silence.", 'angry')])
outro('v2summit', [('elias', "She destroyed the only chance for a bloodless transition. Now there's only surgery.", 'worried'),
                   ('kaede', "There was never going to be a bloodless one, Elias. You just wanted to be the one holding the knife.", 'calm'),
                   ('elias', "...Maybe I did.", 'calm')],
      art='p_summit',
      narration=["The Thorned Saint had once been Valeriana, who saved three hundred children and asked one question too many. Nobody at the summit knew her name. Kaede wrote it down anyway."])

intro('m10', 'earthfall_radio', 'The Earthfall Lens', 'The Auralis Basin',
      ["The Auralis Basin is salt flats and silence, and mirrors as big as cathedrals. In the middle sits the Earthfall Lens, like a collapsed star.",
       "It is the place where the two worlds breathe into each other. The old books called it the Reciprocal Breath."],
      [('gwynir', "The salt isn't tears. It's the residue of a contract that was burned instead of signed.", 'calm'),
       ('rhyza', "See? Even the furball thinks that's nonsense.", 'calm'),
       ('kaede', "Elias will be at the Lens. Aureon's watching through him.", 'calm'),
       ('rovan', "Then we hit every anchor at once and don't give him time to blink.", 'calm')])
outro('m10', [('tess', "Paragraph four, subsection B. Atmospheric anomalies of angelic origin. Hazard pay triples.", 'calm'),
              ('orphion', "The weight... the Archive is landing on my Tide. It is a gravity of grief.", 'worried')],
      art='p_archive',
      narration=["The Luminous Archive came down out of the sky like a slow white fortress, and Aureon stepped out of the light. He did not look like a monster.",
                 {'bg': 'p_still'},
                 "He offered them the Painless Peace. When they refused, he showed them what it meant. Oakhaven went still. Alive, breathing, smiling. Finished.",
                 "I will give you three days, the angel said. The choice, ironically, is yours.",
                 "End of Volume Two."])

# ================================================================ VOLUME III
intro('v3forget', 'p_forget', 'Cities That Forget', 'Volume III: The Last Open Sky',
      ["The Great Stillness didn't arrive like a storm. It came in like fog, smelling of ozone and pressed flowers.",
       "First people forgot what they owed. Then the arguments. Then the people they loved. The names went last."],
      [('Stilled merchant', "It's so peaceful here. I had a headache this morning, and now I don't. Isn't that a miracle?", 'calm'),
       ('rhyza', "It's a lie.", 'angry'),
       ('Stilled merchant', "Is it? If I don't feel the pain, does it matter if the cause is still there?", 'calm'),
       ('kaede', "It matters. Rhyza, get the boats. I'll start writing names.", 'calm')])
outro('v3forget', [('Woman on the boat', "Please. I can't find the word for myself.", 'worried'),
                   ('kaede', "It's Liss. Your name is Liss. I wrote it down when you told me this morning.", 'calm'),
                   ('Woman on the boat', "...Liss. Yes. Thank you.", 'calm')])

intro('v3barricade', 'mothknives', 'The Quiet Barricade', 'The Thornward March',
      ["The mud of the March had declared war on the Mothknife Company, and it was winning. Four hundred civilians. One bridge. Bog-onions for dinner again."],
      [('milt', "Bog-onions are, at best, fibrous disappointments.", 'calm'),
       ('pip', "Something's singing on the ridge. It's not a bird. It's the Choir.", 'worried'),
       ('Gully', "It's a marsh-warbler, ma'am. Listen. That's a real one. The music up there's the lie.", 'calm'),
       ('tess', "The Stillness hates complexity. So we stay complicated. Move.", 'calm')])
S['v3barricade_gully'] = [
    {'music': 'story'},
    cam(dist=3.4, h=1.7, yaw=1.2, orbit=20, dur=14, lookH=1.2),
    say('pip', "Captain! They're herding the stragglers into the white!", 'worried'),
    say('Gully', "I've got the toolbox, Cap'n. And a spare bootlace.", 'calm'),
    say('tess', "Gully, no!", 'angry'),
    anim('call_out'),
    bg('p_gully', dur=30, z=(1.0, 1.1)),
    nar("Old Gully went back for a man who had stopped walking. He shouted at him the whole way. He got him moving. Then he sat down on a rock, and didn't get up."),
    say('pip', "Gully? Don't let it take him!", 'worried'),
    say('milt', "It can't take him, Pip. He was already gone. The Saint can't still a heart that's already stopped.", 'calm'),
    OFF,
]
outro('v3barricade', [('edda', "He died for a loose stone.", 'worried'),
                      ('milt', "It wasn't just the stone, Edda. He was tired. He'd been tired for a long time.", 'calm'),
                      ('tess', "Write his name on the first page, Kaede. Gully. Just Gully. He'd hate anything longer.", 'calm')])

intro('v3eggs', 'nymra', 'The Debt of Eight Eggs', 'The Nine-Mouthed Fen',
      ["Above the cypress canopy the sky had gone flat and white, the colour of a cataract. Even the frogs had stopped.",
       "Queen Nymra rose out of the black water herself, which she had never done in front of anyone."],
      [('rhyza', "It's like a warm blanket that's trying to smother you. Even my fire feels like it's being asked to apologise.", 'angry'),
       ('nymra', "My reliquary is under siege, Bloomblade. The Saint of the Measured Hand.", 'calm'),
       ('kaede', "Elias.", 'tense'),
       ('nymra', "He does not wait for morality to catch up with his duty. You might.", 'calm')])
outro('v3eggs', [('nymra', "You kept your word. Here is mine. The first covenant was not a wall. It was a trade.", 'calm'),
                 ('gwynir', "Memory for stability. Both worlds agreed. Haven turned it into a harvest.", 'calm'),
                 ('kaede', "And Elias?", 'calm'),
                 ('nymra', "Walked into my Fen without his staff. He asked for you by name. I haven't eaten him. Yet.", 'calm')],
      art='p_miri',
      narration=["In Oakhaven a girl called Miri had asked the Saint to make the light go away, so she could find her mother. He made it brighter. Her mother looked at her and asked who she was.",
                 "Elias Mercer had pulled a child out of a flood once. It was the last thing he did on Earth. He decided he would rather be that man."])

intro('v3rekindle', 'brom', 'Gravenchant Rekindled', 'The Iron Forest',
      ["The Iron Forest is not trees. It's pipes and pillars grown out of the mountain by a process the City-Leagues forgot how to do centuries ago.",
       "The Primary Forge had been beating wrong for three days. Ever since the Stillness reached the Deeps."],
      [('brom', "Nymra sent me a dream. Silk-wrapped, very rude. My ancestors built Root-Forges to keep the living and the dead arguing with each other.", 'calm'),
       ('Horgar', "Those are myths, Brom.", 'worried'),
       ('brom', "Nothing crosses unchanged, Horgar. If we open the regulators, we force the breath back in.", 'calm'),
       ('kaede', "And if you're wrong?", 'calm'),
       ('brom', "Then I'll be the first dwarf ever drowned in his own argument. Fitting, really.", 'calm')])
outro('v3rekindle', [('Horgar', "I can hear it. The union hall's shouting again. They're shouting about overtime!", 'calm'),
                     ('brom', "Best sound in the world. Now let's go and wake up everyone else.", 'calm')])

intro('v3pack', 'rovan', 'The Pack Without a King', 'The Direfen Highlands',
      ["The Highlands were being washed out. The blue-black crags had gone soft and pastel, like a painting left in the sun.",
       "The wolf-spirit in Rovan's bones was whimpering. It couldn't find a scent. The world was losing its smell."],
      [('Elara', "He says we don't have to remember the hunger any more. He says names are just walls we build to keep each other out.", 'calm'),
       ('rovan', "Do you remember your brother's name, Elara?", 'calm'),
       ('Elara', "I... it'll come to me.", 'worried'),
       ('rovan', "It will. I promise.", 'calm')])
outro('v3pack', [('Lord Harl', "The wolves don't vote, Rovan!", 'angry'),
                 ('rovan', "We're not just wolves any more. If we try to be, we'll die like animals. I'll lead. I won't rule.", 'calm'),
                 ('gwynir', "That might be the most Direfen thing anyone has ever said.", 'calm')])

intro('v3names', 'gwynir', 'Glasswinter Names', 'The Glasswinter Reach',
      ["The silence of the Reach wasn't a forest holding its breath. It was a library after the last candle went out.",
       "Under the aurora, the ice hums. Gwynir calls it veilglass. Mossbit calls it shiny."],
      [('Mossbit', "We aren't eating the mules, are we? They have very expressive eyebrows.", 'worried'),
       ('gwynir', "We aren't eating the mules, Mossbit.", 'calm'),
       ('rhyza', "Nymra's gifts always come with a hook. I'm starting to think we're the ones being served.", 'calm'),
       ('gwynir', "Everyone gets a say in the world after this. Even people who haven't been born yet.", 'calm'),
       ('Mossbit', "Especially the rabbits?", 'calm'),
       ('gwynir', "Especially the rabbits.", 'calm')])
outro('v3names', [('gwynir', "The Moonbone Key. A memory made solid in bone. It opens the way down to the Choir Below.", 'calm'),
                  ('Mossbit', "It's mine. I found it. I want it on a string.", 'calm'),
                  ('rhyza', "Fine. A string. But you're not wearing it into the Archive.", 'calm')])

intro('m11', 'p_still', 'Sunspire Siege', 'Haven',
      ["The golden wheat below the Red-Glass Ridge didn't sway. A field that had been told to be perfect, and obeyed.",
       "Behind Rovan came everyone. Direfen shield-packs, Sable silks, Karthan rail-tanks hissing steam, and a sea of violet slime that refused to be called a resource."],
      [('rovan', "We don't have time for a proper siege. If we wait, the Stillness reaches the camp.", 'calm'),
       ('kaede', "Then we break the consensus. Remind them the world's supposed to be loud.", 'calm'),
       ('milt', "Reality Stew! It smells like a tavern floor after a riot. It's a memory in a bowl.", 'calm'),
       ('orphion', "By accessing the Mirror Tide you have agreed to publicly acknowledge the Slime Sea as a cultural superpower!", 'calm')])
outro('m11', [('Elara', "Leo? Leo! I remember the calf. I remember the calf, Kael, make them stop!", 'worried'),
              ('kaede', "Cry now. It's allowed. We have a lot of names to remember.", 'calm'),
              ('rovan', "The gates are open. Kaede, Rhyza's gone ahead on her own. The Iron Sept.", 'tense')])

intro('v3purge', 'rhyza', 'The Last Purgation', 'The Auralis Basin',
      ["The sky over the Basin was a ceiling of beaten gold. No wind. No birds. Rhyza walked across the salt on purpose, crooked, leaving black footprints.",
       "In this world of the Great Stillness, anger was the only thing that still felt like oxygen."],
      [('rhyza', "Hey. Do you even know who I am? I'm the monster.", 'angry'),
       ('Stilled acolyte', "No consent, no consequence. There's nothing to forgive here.", 'calm'),
       ('rhyza', "There's everything to forgive here. That's the point.", 'angry')],
      act=('no', 'arms_folded'))
outro('v3purge', [('Commander Vane', "Why didn't you kill me?", 'worried'),
                  ('rhyza', "Because the dead need witnesses more than they need revenge. Kaede taught me that. Don't tell her.", 'calm'),
                  ('kaede', "Too late.", 'calm')])

intro('v3ascent', 'p_ascent', 'The Last Open Sky', 'The Sunspire',
      ["The sky above the Sunspire had become polished opal. A baker stood in the street with flour on his hands, watching a light that promised him he'd never worry about the price of grain again.",
       "Kaede, Rhyza and Gwynir went up into the Archive. Rovan stayed on the road."],
      [('rovan', "Gwynir, you get to the names. Rhyza, you get to the fire. Kaede, you get to him.", 'calm'),
       ('kaede', "And you?", 'calm'),
       ('rovan', "I'll hold the road. Somebody has to make sure there's a way home.", 'calm')])
outro('v3ascent', [('tess', "Mothknives! Get them moving! There's a world out there that needs eating and I'm not letting an angel tell me I'm full!", 'calm'),
                   ('rovan', "Go on, Kaede. Finish it.", 'calm')])

intro('m12', 'aureon', 'Aureon Unblinking', 'The Luminous Archive',
      ["Inside the Archive the silence was not empty. It was subtracted. Every echo had been surgically taken out.",
       "Millions of souls drifted in the amber well like diamond teardrops, each one a little loop of a happy moment with the beginning and end cut off."],
      [('elias', "I helped build the catalogues for this sector. We called it narrative optimisation.", 'worried'),
       ('gwynir', "Torin of the Fanghold. I knew Torin. He was the loudest man in the Fanghold. This summary doesn't even mention his voice.", 'angry'),
       ('kaede', "We're not here to optimise anything. We're here to bring back the noise.", 'calm'),
       ('rhyza', "And if anybody starts singing hymns they didn't learn in the seminary, Milt hits them with the ladle.", 'calm')])
CREDITS = [
    '#Spiritveil', 'Musou of the Open Sky', '',
    '#From the novels', 'Petals at the Broken Gate', 'Crown of the Mirror Tide', 'The Last Open Sky', 'by Stephen M Marsh', '',
    '#The Waykeepers', 'Kaede Vale', 'Rovan Direfang', 'Gwynir Sablehorn and Mossbit', 'Rhyza Emberveil',
    'Brom Gravenchant', 'Elias Mercer', 'Maura and Choirboy', '',
    '#The Mothknife Company', 'Tess Rooke', 'Pip', 'Edda', 'Brother Milt', 'Gully', '',
    '#Music', 'The Road Remains', 'Her Pink Ribbon', 'Before the Horns', 'Waykeepers',
    'Saint of the Measured Hand', 'Names Counted', 'The Lantern Went Out', 'Grave-Hills at Dusk',
    'Petals Against the Storm', 'The Fanghold Cairns', 'Direfang', 'Third Lantern', 'The Web-Court',
    'Road Tax of Saints', 'The Great Stillness', 'Bellfort Under Bloom', 'The Thorned Saint',
    'Gravenchant Underload', 'Crown-Reef Rising', 'The Choir Below', 'Nothing Crosses Unchanged',
    'Songs made with Suno', '',
    '#Made with', 'Godot Engine', 'Character models made with Meshy',
    'Universal Animation Library by Quaternius', '',
    '#For everyone who was counted', '', 'The dead remember the living.', '', '', 'Thank you for playing.',
]

S['m12_out'] = [
    {'music': 'story'},
    cam(dist=3.6, h=1.8, yaw=0.9, orbit=36, dur=20, lookH=1.3), anim('call_out'), wait(1.0),
    say('Aureon', "I was created to protect. I was the solution.", 'worried'),
    say('kaede', "Then you forgot the first law. Nothing crosses unchanged. Not even you.", 'calm'),
    {'flash': '#ffffff'}, {'shake': 0.6},
    bg('map_nareth', dur=40, z=(1.0, 1.2)),
    nar("The silence didn't break all at once. It cracked, like ice in a thaw, with a sound like a thousand heavy books closing."),
    nar("Then the wind came back. Real wind, smelling of wet stone and woodsmoke. Then the crows. Then people."),
    say('rhyza', "It's so loud. I forgot how loud the world is.", 'calm'),
    say('kaede', "That's the sound of people having to make their own mistakes again. It's a terrible sound. I missed it.", 'calm'),
    bg('p_names', dur=30, z=(1.0, 1.12)),
    nar("Gwynir began giving back the names. There were millions. She said she'd be at it until the next age, and that it was the best work she had ever had."),
    nar("Orphion got his seat at the table. A very dry table. Rovan got his federation, which he says is a disaster every single day. But they're talking."),
    bg('p_dawn', dur=40, z=(1.12, 1.0)),
    nar("Years later, on a road through the grave-hills that doesn't ask for passwords any more, two women are walking."),
    say('rhyza', "You never did tell me what's in that silk bundle.", 'calm'),
    say('kaede', "A reminder. Even the best solutions come with a price.", 'calm'),
    say('rhyza', "As long as it's not cheese. A good cheese is hard to find these days.", 'calm'),
    nar("The road did not end where the map said it should. It just went on."),
    {'music': 'menu'}, {'duck': 0.0},
    title('THE ROAD REMAINS', '', 6.0),
    bg('cover_vol3', dur=200, z=(1.0, 1.15)),
    {'credits': CREDITS, 'dur': 150},
    OFF,
]


def clean(o):
    if isinstance(o, str):
        assert '—' not in o and '–' not in o, o
        return o
    if isinstance(o, list):
        return [clean(x) for x in o]
    if isinstance(o, dict):
        return {k: clean(v) for k, v in o.items()}
    return o


missing = [m for m in MIS if m + '_in' not in S]
assert not missing, missing
json.dump({'SCENES': clean(S)}, open(OUT, 'w'), indent=1)
print('wrote', len(S), 'scenes to', OUT)
