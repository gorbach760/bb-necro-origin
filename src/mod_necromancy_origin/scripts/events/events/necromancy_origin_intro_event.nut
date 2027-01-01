// Modelled on scripts/events/events/legends/scenario/legend_solo_necro_intro_event.nut
this.necromancy_origin_intro_event <- this.inherit("scripts/events/event", {
	m = {},
	function create()
	{
		this.m.ID = "event.necromancy_origin_intro";
		this.m.IsSpecial = true;
		this.m.Screens.push({
			ID = "A",
			Text = "[img]gfx/ui/events/event_29.png[/img]{Your brother died on a Tuesday, of a cough that the barber-surgeon swore was nothing. You remember the weight of him in the cart, and how the priest hurried through the words because the rain was coming. You remember thinking that a life should not be closed so quickly, like a ledger with half its pages still blank.\n\n So you went looking. Nine years you looked. You copied out the marginalia of a plague-doctor\'s journal in a monastery cellar until your fingers cramped. You traded a good horse for eleven pages torn from a book that had no title and no author, only a smell. You paid a hedge-witch in the eastern marshes with two of your own teeth, and she laughed at you, and then she told you what you needed to know. Somewhere along the way you stopped calling it grief and started calling it work.\n\n And then, on a cold night in your father\'s house, with the shutters barred and the candles guttering in a wind that came from nowhere — it worked.\n\n He sat up. He knew your name. Whatever else the priests may say about what came back, %SPEECH_ON%he knew your name%SPEECH_OFF%, and he said it, and for one moment the nine years were worth every tooth.\n\n The neighbours did not see it that way.\n\n They came with lanterns and with the miller\'s dogs. They did not ask questions, because they had already decided on the answer. They hanged him from the oak at the crossroads where the carts turn for market — the same oak you both climbed as boys — and they stood beneath him until he stopped moving a second time. That is what they called it. Laying him to rest. As though it were a kindness. As though they had done you a favour.\n\n They did not hang you. The elder held up a hand and said that spilling your blood would only put the taint in the soil, and that there had been enough witchery in this village for one lifetime. So they broke your fingers instead, and put you on the road with your books and your coat, and told you that if you were ever seen within a day\'s walk of that oak again, they would send word to the Inquisition, and the Inquisition would take their time with you.\n\n You walked until the lanterns were gone. You did not weep. You have found, in nine years, that weeping accomplishes very little.\n\n Here is what you have instead. There is a war somewhere, and where there is war there is a field, and on that field there are men lying face-down in the mud who will never be paid, never be buried, never be counted. The living charge coin for their swords. The dead, in your experience, are far more reasonable about wages.\n\n Let the villagers keep their oak. Let the priests keep their rope. You will build something out of what everyone else throws away, and one day you will stand in front of those small frightened people and explain, slowly, so that even they might follow, that this was never heresy — only a craft too new for them to have found a word for it yet.\n\n The road ahead is long, and the ground is full of recruits.}",
			Image = "",
			Banner = "",
			List = [],
			Characters = [],
			Options = [
				{
					Text = "The dead do not haggle. Let us find work.",
					getResult = @(_event) 0
				},
				{
					Text = "One day I will come back to that oak.",
					getResult = @(_event) 0
				}
			],
			function start( _event )
			{
				this.logInfo("[NecroOrigin] intro event fired");
			}
		});
	}

	function onUpdateScore() {}

	function onPrepare()
	{
		this.m.Title = "What They Left Beneath The Oak";
	}

	function onPrepareVariables( _vars ) {}
	function onClear() {}
});
