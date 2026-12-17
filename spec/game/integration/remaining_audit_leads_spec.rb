# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Remaining audit leads" do
  include_context "two player game"
  let(:game) { Magic::Game.new(enforce_priority: true) }
  before { go_to_main_phase! }

  def smash
    bear = ResolvePermanent("Grizzly Bears")
    card = Card("Siege Smash")
    p1.hand.add(card)
    p1.add_mana(red: 2)
    p1.cast(card: card) do |action|
      action.auto_pay_mana
      action.choose_mode(Magic::Cards::SiegeSmash::Pump) { _1.targeting(bear) }
    end
    expect(game.stack.split_second?).to be(true)
  end

  def spray
    card = Card("Spark Spray")
    p1.hand.add(card)
    p1.add_mana(red: 1)
    card
  end

  it "F01 excludes cycling from legal actions during split second" do
    smash
    spray
    expect(game.legal_actions(p1).grep(Magic::Actions::Cycle).size).to eq(0)
  end

  it "F02 rejects cycling during split second before payment" do
    smash
    card = spray
    expect { p1.cycle(card: card) { _1.pay_mana(red: 1) } }.to raise_error(Magic::IllegalAction)
    expect(card.zone).to equal(p1.hand)
    expect(p1.mana_pool[:red]).to eq(1)
    2.times { game.pass_priority! }
    p1.cycle(card: card) { _1.pay_mana(red: 1) }
    expect(game.stack.first).to be_a(Magic::Actions::Cycle)
  end

  it "F03 rejects instant-speed loyalty activation during split second" do
    walker = ResolvePermanent("Teferi, Master of Time")
    smash
    expect { p1.activate_loyalty_ability(ability: walker.loyalty_abilities.first) }.to raise_error(Magic::IllegalAction)
    expect(walker.loyalty).to eq(3)
  end

  it "K01 permits mana abilities during split second" do
    forest = ResolvePermanent("Forest")
    smash
    expect { p1.activate_ability(ability: forest.activated_abilities.first) }.to change { p1.mana_pool[:green] }.by(1)
  end

  it "K02 rejects a regular nonmana activation without sacrificing its source" do
    dog = ResolvePermanent("Selfless Savior")
    bear = ResolvePermanent("Grizzly Bears")
    smash
    expect { p1.activate_ability(ability: dog.activated_abilities.first) { _1.targeting(bear) } }.to raise_error(Magic::IllegalAction, /split second/)
    expect(game.battlefield).to include(dog)
  end

  def ninja_window
    attacker = ResolvePermanent("Grizzly Bears")
    4.times { game.pass_priority! }
    p1.declare_attacker(attacker: attacker, target: p2)
    current_turn.finish_declarations!
    2.times { game.pass_priority! }
    current_turn.finish_declarations!
    expect(current_turn.step?(:declare_blockers)).to be(true)
    card = Card("Kaito, Bane of Nightmares")
    p1.hand.add(card)
    [attacker, card]
  end

  def activate_ninja(attacker, card)
    p1.add_mana(blue: 2, black: 1)
    p1.ninjutsu(card: card, attacker: attacker) { _1.pay_mana(generic: { blue: 1 }, blue: 1, black: 1) }
  end

  it "F06 rejects ninjutsu during split second without returning the attacker" do
    attacker, card = ninja_window
    smash
    expect { activate_ninja(attacker, card) }.to raise_error(Magic::IllegalAction, /split second/)
    expect(game.battlefield).to include(attacker)
  end

  it "F07 includes an activated ninjutsu ability in the counterable ability list" do
    activate_ninja(*ninja_window)
    expect(game.stack.first).to be_a(Magic::Actions::Ninjutsu)
    ninja = game.stack.first
    expect(game.stack.abilities.include?(ninja)).to be(true)
    counter = Card("Sublime Epiphany", owner: p2)
    p2.hand.add(counter)
    game.pass_priority!
    p2.add_mana(blue: 6)
    p2.cast(card: counter) do |action|
      action.auto_pay_mana
      action.choose_mode(Magic::Cards::SublimeEpiphany::CounterTargetActivatedOrTriggeredAbility) { _1.targeting(ninja) }
    end
    2.times { game.pass_priority! }
    expect(game.stack).to be_empty
    expect(p1.hand).to include(ninja.card, ninja.attacker.card)
    expect(game.battlefield).not_to include(ninja.attacker)
  end

  def copy_with_flare(spell)
    flare = Card("Flare of Duplication")
    p1.hand.add(flare)
    p1.add_mana(red: 3)
    p1.cast(card: flare) { _1.auto_pay_mana.targeting(spell) }
    2.times { game.pass_priority! }
  end

  def breakfast
    a, b, c = Array.new(3) { ResolvePermanent("Grizzly Bears") }
    spell = Card("Second Breakfast")
    p1.hand.add(spell)
    p1.add_mana(white: 3)
    original = p1.cast(card: spell) { _1.auto_pay_mana.targeting(a, b) }
    copy_with_flare(original)
    expect(game.choices.first).to be_a(Magic::Choice::MayCopyTargets)
    [a, b, c]
  end

  it "F04 keeps both target slots when changing one of two targets" do
    a, b, c = breakfast
    game.resolve_choice!
    game.resolve_choice!(target: c)
    # The UI can ask about the other slot separately, or retain it automatically.
    game.skip_choice! if game.stack.pending_choices?
    copy = game.stack.spells.grep(Magic::Stack::SpellCopy).fetch(0)
    expect(copy.targets.size).to eq(2)
    expect(copy.targets).to include(c)
    expect((copy.targets & [a, b]).size).to eq(1)
  end

  it "checks the final set, allows swaps and leaves the original spell untouched" do
    a, b, = breakfast
    game.resolve_choice!
    events = current_turn.events.grep(Magic::Events::BecameTarget).size
    expect { game.resolve_choice!(target: b) }.to raise_error(ArgumentError)
    expect(current_turn.events.grep(Magic::Events::BecameTarget).size).to eq(events)
    expect { game.resolve_choice!(targets: [a]) }.to raise_error(ArgumentError)
    expect { game.resolve_choice!(targets: [a, a]) }.to raise_error(ArgumentError)
    expect { game.resolve_choice!(target: p2) }.to raise_error(ArgumentError)
    game.resolve_choice!(targets: [b, a])
    expect(game.stack.spells.map(&:targets)).to eq([[b, a], [a, b]])
    expect(current_turn.events.grep(Magic::Events::BecameTarget).size).to eq(events + 2)
  end

  it "retains an illegal unchanged slot and resolves only the surviving target" do
    a, _, c = breakfast
    a.phase_out!
    game.resolve_choice!
    game.resolve_choice!(index: 1, target: c)
    expect(game.stack.first.targets).to eq([a, c])
    2.times { game.pass_priority! }
    expect(c.power).to eq(4)
  end

  it "chooses the two Twinning Staff copies independently after save and restore" do
    ResolvePermanent("Twinning Staff")
    a, b, c = breakfast
    game.resolve_choice!
    game.resolve_choice!(target: c)
    expect(game.stack.first.targets).to eq([c, b])
    restored = Marshal.load(Marshal.dump(game))
    choice = restored.choices.first
    expect(choice.original_targets.size).to eq(2)
    restored.resolve_choice!(index: 1, target: restored.stack.first.targets.first)
    first, second, original = restored.stack.spells
    expect(first.targets).to eq([original.targets.first, second.targets.first])
    expect(second.targets.last).to equal(original.targets.last)
    expect(game.stack.spells.last.targets).to eq([a, b])
  end

  it "retains the original division when copying a divided activated ability" do
    mob = ResolvePermanent("Mogg Mob")
    ability = mob.activated_abilities.first
    bear = ResolvePermanent("Grizzly Bears")
    p1.activate_ability(ability: ability) { _1.targeting(p2, bear, distribution: { bear => 2, p2 => 1 }) }
    Magic::CopyEffect.resolve_with_choice!(actor: bear, receiver: ability, targets: [p2, bear])
    game.resolve_choice!
    game.resolve_choice!(index: 1, target: p1)
    2.times { game.pass_priority! }
    expect([p1.life, p2.life]).to eq([18, 19])
    expect(bear.damage).to eq(0)
  end

  it "retargets a copied mode without changing the original" do
    spell = Card("Sublime Epiphany")
    p1.hand.add(spell)
    p1.add_mana(blue: 6)
    original = p1.cast(card: spell) do |action|
      action.auto_pay_mana
      action.choose_mode(Magic::Cards::SublimeEpiphany::DrawsCard) { _1.targeting(p1) }
    end
    copy_with_flare(original)
    game.resolve_choice!
    game.resolve_choice!(target: p2)
    expect { 2.times { game.pass_priority! } }.to change { p2.hand.count }.by(1)
    expect { 2.times { game.pass_priority! } }.to change { p1.hand.count }.by(1)
  end

  it "lets the first-legal agent keep both original slots" do
    a, b, = breakfast
    agent = Magic::Agents::FirstLegalAgent.new
    2.times { game.resolve_choice!(**agent.resolve_choice(game, game.choices.first)) }
    expect(game.stack.first.targets).to eq([a, b])
  end

  it "K03 keeps both targets when the player declines retargeting" do
    a, b, = breakfast
    game.skip_choice!
    expect(game.stack.spells.first.targets).to eq([a, b])
  end

  it "F05 lets the copy controller make Opt's decision" do
    opt = Card("Opt", owner: p2)
    p2.hand.add(opt)
    p2.add_mana(blue: 1)
    game.pass_priority!
    original = p2.cast(card: opt) { _1.auto_pay_mana }
    game.pass_priority!
    copy_with_flare(original)
    expect(game.stack.spells.first.controller).to equal(p1)
    2.times { game.pass_priority! }
    expect(game.choices.first.chooser == p1).to be(true)
    restored = Marshal.load(Marshal.dump(game))
    copier = restored.choices.first.chooser
    caster = restored.stack.spells.first.controller
    expect { restored.skip_choice! }.to change { copier.hand.count }.by(1)
    2.times { restored.pass_priority! }
    expect(restored.choices.first.chooser).to equal(caster)
    expect { restored.skip_choice! }.to change { caster.hand.count }.by(1)
    expect(caster.graveyard.first.name).to eq("Opt")
  end
end
