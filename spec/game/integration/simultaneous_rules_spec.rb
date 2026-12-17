# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Simultaneous changes and competing requirements" do
  include_context "two player game"
  let(:game) { Magic::Game.new(enforce_priority: true) }
  let(:p3) { Magic::Player.new(name: "P3") }

  before do
    go_to_main_phase!
    game.add_player(p3)
    14.times { p3.library.add(Card("Forest", owner: p3)) }
  end

  def bear(owner = p1) = ResolvePermanent("Grizzly Bears", owner: owner)
  def pass_round = game.remaining_players.size.times { game.pass_priority! }

  it "selects at most one nonland per opponent and returns only the same exiled objects on concession" do
    first, second, third = bear(p2), bear(p2), bear(p3)
    ResolvePermanent("Grasp of Fate")
    expect { game.resolve_choice!(targets: [first, second]) }.to raise_error(ArgumentError)
    game.resolve_choice!(targets: [first, third])
    pass_round
    expect([first.card.zone, third.card.zone]).to eq([game.exile, game.exile])
    third.card.move_to_hand!
    third.card.exile!
    p1.lose!
    expect(first.card.zone).to equal(game.battlefield)
    expect(third.card.zone).to equal(game.exile)
  end

  it "continues the Arbiter discard after a pending opponent leaves" do
    ResolvePermanent("Arbiter of Woe")
    pass_round
    expect(game.choices.first.chooser).to equal(p2)
    p2.lose!
    expect(p3.life).to eq(18)
    expect(p1.life).to eq(22)
    expect(game.choices).to be_empty
  end

  it "uses just the chosen opponent for Gev, then checks life loss before the Lizard enters" do
    ResolvePermanent("Gev, Scaled Scorch")
    p1.add_mana(red: 2, black: 1)
    p1.cast(card: Card("Cindering Cutthroat")) { _1.auto_pay_mana }
    game.resolve_choice!(target: p3)
    pass_round
    expect([p2.life, p3.life]).to eq([20, 19])
    pass_round
    creature = p1.creatures.by_name("Cindering Cutthroat").first
    expect(creature.counters.of_type(Magic::Counters::Plus1Plus1).count).to be >= 1
  end

  it "does not put entry counters on a creature exiled by Containment Priest" do
    ResolvePermanent("Containment Priest")
    dog = ResolvePermanent("Faithful Watchdog", cast: false)
    expect(dog.card.zone).to equal(game.exile)
    expect(dog.counters.of_type(Magic::Counters::Plus1Plus1)).to be_empty
  end

  describe "603.10a" do
    [true, false].each do |first|
      it "keeps the death listener when the Archer enters #{first ? 'first' : 'last'}" do
        bear(p2) unless first
        archer = ResolvePermanent("Poison Tip Archer")
        bear(p2) if first
        Card("Decree of Pain").resolve!
        expect(game.pending_triggers.map(&:actor)).to eq([archer])
        expect(game.battlefield.creatures).to be_empty
        game.tick!
        expect { pass_round }.to change { p2.life }.by(-1)
      end
    end

    it "destroys Extinguish All Hope's creatures together, so the dying Archer sees the Bear" do
      archer = ResolvePermanent("Poison Tip Archer")
      bear(p2)
      Card("Extinguish All Hope").resolve!
      expect(game.pending_triggers.map(&:actor)).to eq([archer])
      expect(game.battlefield.creatures).to be_empty
    end

    it "destroys Split Up's untapped creatures together, so the dying Archer sees the Bear" do
      archer = ResolvePermanent("Poison Tip Archer")
      bear(p2)
      tapped = bear(p2)
      tapped.tap!
      split_up = Card("Split Up", owner: p1)
      p1.hand.add(split_up)
      p1.add_mana(white: 3)
      p1.cast(card: split_up) do |action|
        action.pay_mana(generic: { white: 1 }, white: 2)
        action.choose_mode(Magic::Cards::SplitUp::DestroyUntapped)
      end
      pass_round
      expect(game.battlefield.creatures).to eq([tapped])
      expect(game.stack.map(&:actor)).to eq([archer])
      expect { pass_round }.to change { p2.life }.by(-1)
    end

    it "keeps replacement sources for the whole board wipe and moves each card once" do
      stone = ResolvePermanent("Stone of Erech")
      victim = bear(p2)
      Card("Gaze of Granite").resolve!(value_for_x: 3)
      expect(stone.card.zone).to equal(p1.graveyard)
      expect(victim.card.zone).to equal(game.exile)
      expect(game.exile.count(victim.card)).to eq(1)
      expect(p2.graveyard).to be_empty
      expect(current_turn.events.grep(Magic::Events::CreatureDied)).to be_empty
    end

    it "uses control before an Aura and its host leave together" do
      host = bear(p2)
      aura = ResolvePermanent("Ghoulish Impetus")
      aura.attach_to!(host)
      host.gain_control_while_attached!(aura)
      Magic::Permanent.move_together([aura, host], &:sacrifice!)
      death = current_turn.events.grep(Magic::Events::CreatureDied).last
      expect(death.controller).to equal(p1)
      expect(death.permanent.controller).to equal(p1)
      expect(host.card.zone).to equal(p2.graveyard)
    end

    it "resumes a saved sacrifice decision when the middle player concedes" do
      chosen = bear
      bear
      2.times { bear(p2) }
      bear(p3)
      Magic::Choice::SacrificeCreatures.each_player(actor: chosen, amount: 1)
      game.resolve_choice!(sacrifices: [chosen])
      saved = Marshal.load(Marshal.dump(game))
      active, leaving, last = saved.turn_order
      expect(saved.choices.first.chooser).to equal(leaving)
      leaving.lose!(conceded: true)
      expect(saved.choices).to be_empty
      expect(active.creatures.count).to eq(1)
      expect(last.creatures).to be_empty
      expect(saved.current_turn.events.grep(Magic::Events::PermanentSacrificed).size).to eq(2)
    end

    it "collects sacrifices in turn order before moving anyone's creatures" do
      archer = ResolvePermanent("Poison Tip Archer")
      bear
      victim = bear(p2)
      bear(p2)
      forced = bear(p3)
      Magic::Choice::SacrificeCreatures.each_player(actor: archer, amount: 1)
      expect(game.choices.first.chooser).to equal(p1)
      game.resolve_choice!(sacrifices: [archer])
      expect(game.choices.first.chooser).to equal(p2)
      expect(game.battlefield).to include(archer, victim, forced)
      game.resolve_choice!(sacrifices: [victim])
      expect(game.choices.first.triggers.map { _1.event.permanent }).to contain_exactly(victim, forced)
    end
  end

  describe "508.1d" do
    def goad(creature, player)
      ResolvePermanent("Ghoulish Impetus", owner: player).attach_to!(creature)
    end

    def declare
      skip_to_combat!
      pass_round
    end

    def defenders(creature)
      game.legal_actions(p1).grep(Magic::Actions::DeclareAttacker).select { _1.attacker == creature }.map(&:target)
    end

    it "rejects a goader and a planeswalker if a different player can be attacked" do
      creature = bear
      walker = ResolvePermanent("Teferi, Master of Time", owner: p3)
      goad(creature, p2)
      declare
      expect(defenders(creature)).to eq([p3])
      [walker, p2].each do |target|
        p1.declare_attacker(attacker: creature, target: target)
        expect { current_turn.finish_declarations! }.to raise_error(Magic::Game::CombatPhase::IllegalAttack)
        expect(creature).not_to be_tapped
      end
      p1.declare_attacker(attacker: creature, target: p3)
      current_turn.finish_declarations!
      expect(creature).to be_tapped
    end

    it "allocates a shared attack slot to the creature satisfying more requirements" do
      first, second = bear, bear
      goad(first, p2)
      allow(second).to receive(:must_attack?).and_return(true)
      cap = Class.new(Magic::StaticAbility) do
        def attacker_limit(_player) = 1
      end
      source = bear(p2)
      allow(source).to receive(:static_abilities).and_return([cap.new(source: source)])
      declare
      p1.declare_attacker(attacker: second, target: p3)
      expect { current_turn.finish_declarations! }.to raise_error(Magic::Game::CombatPhase::IllegalAttack)
      current_turn.reset_declarations!
      p1.declare_attacker(attacker: first, target: p3)
      expect(defenders(second)).to be_empty
      current_turn.finish_declarations!
      expect(first).to be_tapped
      expect(second).not_to be_tapped
    end

    it "satisfies both goaded attackers when only one may attack the preferred defender" do
      first, second = bear, bear
      [first, second].each { goad(_1, p2) }
      cap = Class.new(Magic::StaticAbility) do
        def attacker_limit_against(_player, target)
          1 if target == controller
        end
      end
      source = bear(p3)
      allow(source).to receive(:static_abilities).and_return([cap.new(source: source)])
      declare
      p1.declare_attacker(attacker: first, target: p3)
      expect(defenders(second)).to eq([p2])
      expect { current_turn.finish_declarations! }.to raise_error(Magic::Game::CombatPhase::IllegalAttack)
      p1.declare_attacker(attacker: second, target: p3)
      expect { current_turn.finish_declarations! }.to raise_error(Magic::Game::CombatPhase::IllegalAttack)
      p1.declare_attacker(attacker: second, target: p2)
      current_turn.finish_declarations!
      expect([first, second]).to all(be_tapped)
    end

    it "counts each goader once and permits ties between equally good defenders" do
      creature = bear
      [p2, p2, p3].each { goad(creature, _1) }
      declare
      expect(defenders(creature)).to contain_exactly(p2, p3)
      expect(creature.attack_score(p2)).to eq(3)
      expect { current_turn.finish_declarations! }.to raise_error(Magic::Game::CombatPhase::IllegalAttack)
    end

    it "allows attacking the goader when another player requires an optional payment" do
      creature = bear
      ResolvePermanent("Dáin, Lord Of The Iron Hills", owner: p3)
      p3.enduring_story = true
      goad(creature, p2)
      declare
      p1.add_mana(green: 1)
      p1.declare_attacker(attacker: creature, target: p2)
      current_turn.finish_declarations!
      expect(p1.mana_pool[:green]).to eq(1)
    end

    it "weighs encore against goad and retains ties" do
      creature = bear
      creature.must_attack_this_turn!(p2)
      goad(creature, p2)
      declare
      expect(defenders(creature)).to contain_exactly(p2, p3)
    end

    it "assigns a distinct opponent to each encore token" do
      card = Card("Eumidian Wastewaker")
      p1.graveyard.add(card)
      p1.add_mana(black: 8)
      p1.activate_ability(ability: card.graveyard_abilities.first) { _1.pay_mana(generic: { black: 6 }, black: 2) }
      pass_round
      declare
      expect(p1.creatures.map { defenders(_1) }).to contain_exactly([p2], [p3])
    end
  end

  describe "603.3b and 800.4" do
    def trigger(actor, late: false)
      event = late ? Magic::Events::TriggerDoubled.new(source: actor, permanent: actor) : Magic::Events::BeginningOfUpkeep.new(player: p1)
      Magic::Cards::WolverineRiders::UpkeepTrigger.new(actor: actor, event: event).tap { game.queue_trigger!(_1) }
    end

    it "continues both passes after the active player concedes during trigger ordering" do
      a, b, c = bear, bear(p2), bear(p3)
      late = trigger(b, late: true)
      trigger(a)
      trigger(a)
      third = trigger(c)
      second = trigger(b)
      game.tick!
      expect(game.choices.first.chooser).to equal(p1)
      p1.lose!(conceded: true)
      expect(game.choices).to be_empty
      expect(game.stack.map(&:itself)).to eq([late, third, second])
      expect(game.priority_player).to equal(p2)
    end

    it "keeps new triggers for the next batch when a later seat leaves" do
      a, b, c = bear, bear(p2), bear(p3)
      first = trigger(a)
      second = trigger(a)
      trigger(b)
      third = trigger(c)
      game.tick!
      fresh = trigger(a)
      p2.lose!(conceded: true)
      expect(game.choices.first.choices).to contain_exactly(first, second)
      game.resolve_choice!(target: first)
      expect(game.stack.map(&:itself)).to eq([fresh, third, second, first])
    end

    it "drops a trigger whose required targets vanish and continues with the next seat" do
      shooter = ResolvePermanent("Scrapshooter")
      ResolvePermanent("Barrow Blade", owner: p2)
      ResolvePermanent("Stone of Erech", owner: p2)
      survivor = bear(p3)
      ability = Magic::Cards::Scrapshooter::EntersTrigger.new(actor: shooter, event: nil)
      game.queue_trigger!(ability)
      last = trigger(survivor)
      game.tick!
      expect(game.choices.first).to be_a(Magic::Choice::TriggerTarget)
      p2.lose!(conceded: true)
      expect(game.choices).to be_empty
      expect(game.stack.map(&:itself)).to eq([last])
      expect(game.pending_triggers).to be_empty
    end

    it "resumes the nonactive player's ordering after saving a partially placed batch" do
      a, b, c = bear, bear(p2), bear(p3)
      trigger(a)
      trigger(b)
      trigger(b)
      trigger(c)
      game.tick!
      saved = Marshal.load(Marshal.dump(game))
      active, next_player, last = saved.turn_order
      expect(saved.choices.first.chooser).to equal(next_player)
      active.lose!(conceded: true)
      saved.resolve_choice!(target: saved.choices.first.choices.last)
      expect(saved.stack.map(&:controller)).to eq([last, next_player, next_player])
      expect(saved.pending_triggers).to be_empty
      expect(saved.priority_player).to equal(next_player)
    end

    it "does not count a departed player's earlier pass toward resolving a trigger" do
      trigger(bear(p2))
      game.tick!
      game.pass_priority!
      p1.lose!(conceded: true)
      expect(game.pass_priority!).to eq(:passed)
      expect(game.priority_player).to equal(p3)
      expect(game.pass_priority!).to eq(:resolved)
    end
  end

  describe "101.4 for each opponent's sacrifice" do
    it "collects Voracious Fell Beast's sacrifices, then makes a Food for each" do
      archer = ResolvePermanent("Poison Tip Archer", owner: p2)
      p2_bear = bear(p2)
      p3_bear = bear(p3)
      bear(p3)
      ResolvePermanent("Voracious Fell Beast")
      expect(game.choices.first.chooser).to equal(p2)
      game.resolve_choice!(target: archer)
      expect(archer.zone).not_to be_nil
      game.resolve_choice!(target: p3_bear)
      expect(p2.creatures).to eq([p2_bear])
      expect(p1.permanents.count { _1.name == "Food" }).to eq(2)
      game.tick!
      expect(game.pending_triggers.map(&:actor) + game.stack.map(&:actor)).to eq([archer])
    end

    it "sacrifices Vile Mutilator's enchantments together before anyone picks a creature" do
      enchantments = [p2, p3].map { ResolvePermanent("Glorious Anthem", owner: _1) }
      [p2, p3].each { bear(_1) }
      ResolvePermanent("Vile Mutilator")
      expect(enchantments.map(&:zone)).to all(be_nil)
      expect(game.battlefield.creatures.map(&:controller)).to eq([p1])
    end
  end

  describe "603.3d with a target opponent" do
    it "has Iridescent Vinelasher damage only the opponent chosen as the trigger is stacked" do
      ResolvePermanent("Iridescent Vinelasher")
      forest = Card("Forest", owner: p1)
      p1.hand.add(forest)
      p1.play_land(land: forest)
      game.tick!
      expect(game.choices.first.choices).to contain_exactly(p2, p3)
      game.resolve_choice!(target: p3)
      expect { pass_round }.to change { [p2.life, p3.life] }.from([20, 20]).to([20, 19])
    end
  end

  describe "800.4a and 800.4g" do
    it "returns a creature exiled until Driftgloom Coyote leaves when the Coyote's controller concedes (610.3c)" do
      victim = bear(p2)
      coyote = ResolvePermanent("Driftgloom Coyote")
      game.resolve_choice!(target: victim) if game.choices.any?
      expect(victim.card.zone).to equal(game.exile)
      p1.lose!(conceded: true)
      expect(coyote.zone).to be_nil
      expect(p2.creatures.map(&:card)).to eq([victim.card])
    end

    it "returns Kitesail Freebooter's card to its owner's hand as the Freebooter dies, with no trigger" do
      bolt = Card("Lightning Bolt", owner: p2)
      p2.hand.add(bolt)
      other = Card("Lightning Bolt", owner: p3)
      p3.hand.add(other)
      freebooter = ResolvePermanent("Kitesail Freebooter")
      game.resolve_choice!(target: p2)
      game.tick!
      pass_round
      # Only the targeted opponent loses a card; the single legal card is taken without asking.
      expect(bolt.zone).to equal(game.exile)
      expect(p3.hand.cards).to include(other)
      freebooter.destroy!
      expect(p2.hand.cards).to include(bolt)
      expect(game.pending_triggers).to be_empty
    end

    it "drops a departed player's choice among their own creatures instead of handing it on" do
      winnower = ResolvePermanent("Ruthless Winnower")
      bear(p2)
      game.choices.add(Magic::Cards::RuthlessWinnower::SacrificeChoice.new(actor: winnower, player: p2))
      p2.lose!(conceded: true)
      expect(game.choices).to be_empty
    end

    it "still hands a departed player's choice among other players' creatures to a remaining opponent" do
      bear
      bear(p2)
      other = bear(p3)
      Card("Sadistic Shell Game").resolve!
      expect(game.choices.first.chooser).to equal(p2)
      p2.lose!(conceded: true)
      expect(game.choices.first.chooser).to equal(p3)
      game.resolve_choice!(target: other)
      expect(game.choices).to be_empty
      expect(game.battlefield.creatures.map(&:controller)).to eq([p1])
    end

    it "collects Accursed Marauder's sacrifices together and skips a player who leaves before choosing" do
      mine = bear
      2.times { bear(p2) }
      theirs = bear(p3)
      bear(p3)
      archer = ResolvePermanent("Poison Tip Archer", owner: p3)
      marauder = ResolvePermanent("Accursed Marauder")
      expect(game.choices.first.chooser).to equal(p1)
      game.resolve_choice!(target: mine)
      expect(mine.zone).not_to be_nil
      p2.lose!(conceded: true)
      expect(game.choices.first.chooser).to equal(p3)
      game.resolve_choice!(target: theirs)
      expect(p1.creatures).to eq([marauder])
      expect(p3.creatures).to contain_exactly(archer, satisfy { _1.name == "Grizzly Bears" })
      # Both creatures die at once, so the Archer sees each death (the departed player's creatures left, not died).
      expect(game.pending_triggers.map(&:actor)).to eq([archer, archer])
    end
  end
end
