# put in front of every test by run.sh: heights and skipping the jump
import os, sys, unreal
sys.path.insert(0, os.environ['RR_SCRIPTS']); import ground
gz = lambda x, y: ground.z(x, y) + 110      # where a standing character's middle is, cm
def skip_jump(w):   # the player is back at the PlayerStart, on the ground; bots still come down under parachutes
    G = unreal.GameplayStatics
    for d in G.get_all_actors_of_class(w, unreal.load_class(None, '/Game/Raanana/BP_RaananaDrop.BP_RaananaDrop_C')):
        d.destroy_actor(); G.get_player_pawn(w, 0).set_actor_location(G.get_all_actors_of_class(w, unreal.PlayerStart)[0].get_actor_location(), False, True); G.get_player_pawn(w, 0).call_method('Show Map', (False,)); G.get_player_pawn(w, 0).set_editor_property('Lob', False)
