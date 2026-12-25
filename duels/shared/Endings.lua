--[[
	ENDINGS  (ReplicatedStorage.Duels.Endings)   each fighter's ARCADE ending: a few lines of story shown after
	clearing the ladder, then kept in the PROFILE gallery (Prog.Endings). Original writing; it follows each
	fighter's Lore in DuelConfig.Roster and the tournament's prize, the Last Lantern that grants one wish.
	Endings[NAME] = { Title = "...", Lines = { "...", "...", "..." } }
	Art: none yet. A still for each ending (ART_SPEC 3) would sit behind the text; until then the fighter's
	select art is shown.
]]
return {
	KODI = { Title = "WHAT THE ICE WANTED", Lines = {
		"Kodi climbs onto the glacier with the Last Lantern, and for once Rime walks alongside instead of standing in the way.",
		"The gauntlets flare in the lantern light, and deep under the ice something huge turns over in its sleep and settles.",
		"\"It only wanted to be left alone,\" Kodi says. \"Same as us.\" The pelt goes back on, and the woods get their hunter back.",
	} },
	VOLT = { Title = "PAID IN FULL", Lines = {
		"The prize money clears the debt on the suit to the last coin.",
		"Volt opens the visor's memory and finds every fight he ever had, sent somewhere he does not recognise.",
		"He pulls the recorder out with his own hands. The visor still predicts punches. It just keeps them to itself now.",
	} },
	GANTO = { Title = "THE KEPT VOW", Lines = {
		"Ganto carries the Lantern back to the temple and sets it on the altar, unlit.",
		"\"A wish is a fist that never opens,\" he tells the young monks. \"We will keep this one closed.\"",
		"Outside, he catches sight of Grimhold at the broken gate, and for the first time, he walks over to talk.",
	} },
	ODO = { Title = "ROOTS", Lines = {
		"Odo plants the Lantern's ash in the heart of the forest, where the oldest tree fell last winter.",
		"By spring a sapling stands there, glowing faintly at night.",
		"Sumi hangs a small wooden bird from its first branch. She asked before she carved it.",
	} },
	BRAKKA = { Title = "GRANDMOTHER'S TABLE", Lines = {
		"Brakka wins, and the first thing he does is cook for everyone he beat.",
		"Seiryu stays for seconds, and at last tells him about his grandmother's final: \"She won. I only stayed standing.\"",
		"The cleaver goes up above the hearth. Next spring Brakka plants trees in the wood his family cut, and Odo lets him.",
	} },
	SEIRYU = { Title = "THE LAST PAGE", Lines = {
		"Seiryu reads Pip's history of the tournament by lantern light, all the way through.",
		"They correct one word, then cross out the correction.",
		"\"Leave it,\" Seiryu says. \"The mistakes are how they will know it was true.\"",
	} },
	MARLO = { Title = "LIGHTS ON", Lines = {
		"Marlo spends the prize on lamps, one for every dark corner of the lantern district.",
		"The streets he used to run at night are full of people walking slowly.",
		"He still runs. Now it is only because he likes it.",
	} },
	NYX = { Title = "SIGNAL FOUND", Lines = {
		"Nyx traces Volt's stolen fight data to the betting tables under the shrine.",
		"Every rigged bet goes up on every screen in the city at once.",
		"Vesper watches the feed, laughs, and sends Nyx a job offer. Nyx deletes it. Twice.",
	} },
	RIME = { Title = "THE THAW", Lines = {
		"Rime carries the Last Lantern up the frozen road and sets it in the snow at the top of the pass.",
		"For the first time in a hundred winters the sword drips. Rime watches it shrink, and does not stop it.",
		"By spring the road is open to anyone. Rime still walks it every morning, just to say good morning to travellers.",
	} },
	SUMI = { Title = "WOUND BY HAND", Lines = {
		"Sumi sets the Last Lantern on her workbench and asks the doll why she still moves.",
		"Odette opens the little door over her heart. There is no key inside, only a scrap of red thread, tied in Sumi's grandmother's knot.",
		"\"Oh,\" says Sumi. She ties her own thread beside it. The workshop opens again in the spring, with two names over the door.",
	} },
	TINK = { Title = "OPEN WORKSHOP", Lines = {
		"Tink's inventions sell out on the first day. He gives the plans away on the second.",
		"Every child in the city builds a spark wrench that summer. Most of them work.",
		"He builds Volt a new visor, and this one records nothing at all.",
	} },
	AUREL = { Title = "FOR THE CROWN", Lines = {
		"Aurel kneels before the throne and offers the Lantern to the crown, as he swore he would.",
		"The queen asks what he would wish for. He finds he has no answer.",
		"He asks for leave instead, and rides out to find Grimhold, to finish a conversation they never started.",
	} },
	PIP = { Title = "THE HISTORY", Lines = {
		"Pip wins the tournament he came to write about, which makes for a very awkward final chapter.",
		"He writes it anyway, in the third person, and gives himself no dialogue at all.",
		"Seiryu reads it and says it is the best history ever written. Pip does not believe him.",
	} },
	GRIMHOLD = { Title = "THE GATE", Lines = {
		"Grimhold holds the Lantern and the old war burns in it, the gate breaking again and again.",
		"He does not wish it undone. He goes to the temple and rebuilds the gate, stone by stone, by hand.",
		"On the last day, Ganto lifts the final stone into place beside him.",
	} },
	TESSHIN = { Title = "THE RED THREAD", Lines = {
		"Tesshin follows the red thread to its end and finds Kage waiting at the edge of the shrine.",
		"Neither draws. The thread is cut clean between them, and Tesshin ties the two ends together again.",
		"He never says out loud who Kage was. He does not need to anymore.",
	} },
	KAGE = { Title = "SHADOW AND SHADOW", Lines = {
		"Kage takes the Lantern and walks into the shadows, and nobody sees which way.",
		"Days later, the Lantern turns up on Tesshin's doorstep, cold and unused.",
		"Tied around it is the other end of a red thread.",
	} },
	VESPER = { Title = "THE HOUSE ALWAYS WINS", Lines = {
		"Vesper wins, as the odds always said. Vesper set the odds.",
		"No wish is made. The Lantern goes back to the shrine, for twice its weight in gold.",
		"Then every fighter Vesper ever cheated is paid back in full, and left to wonder why.",
	} },
}
