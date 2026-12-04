package states;

import backend.ClientPrefs;
import backend.Mods;
import backend.ScriptableState;
import flixel.FlxState;
import states.plus.FreeplayStatePlus;
import states.micup.FreeplayStateMicUp;

class FreeplayStateSelector
{
	public static function create():FlxState
	{
		#if HSCRIPT_ALLOWED
		if (Mods.launchedMod != null && Mods.launchedMod.length > 0 && ScriptableState.hasScript('FreeplayState'))
			return ScriptableState.tryCreate('FreeplayState', new FreeplayState());
		#end

		if (ClientPrefs.data.freeplayMenuStyle == 'MicUp')
			return ScriptableState.tryCreate('FreeplayStateMicUp', new FreeplayStateMicUp());
		return ClientPrefs.data.freeplayMenuStyle == 'Plus'
			? ScriptableState.tryCreate('FreeplayStatePlus', new FreeplayStatePlus())
			: ScriptableState.tryCreate('FreeplayState', new FreeplayState());
	}
}

