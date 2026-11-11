# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When you next cast an instant or sorcery spell this turn, copy it. You may choose new targets for the copy." do
  include_context "two player game"

  let(:text) do
    "Parsed Spell Torque {1}{U}\nArtifact\n" \
      "{T}, Remove three charge counters from ~: When you next cast an instant or sorcery spell this turn, copy it. You may choose new targets for the copy.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSpellTorque)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:torque) { ResolvePermanent("Parsed Spell Torque", owner: p1) }

  before { 3.times { torque.add_counter(Magic::Counters.named("charge")) } }

  def activate
    p1.activate_ability(ability: torque.activated_abilities.first)
    game.stack.resolve!
  end

  def cast_bolt_at(target)
    bolt = Card("Lightning Bolt", owner: p1)
    p1.hand.add(bolt)
    p1.add_mana(red: 1)
    p1.cast(card: bolt) { _1.pay_mana(red: 1).targeting(target) }
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "copies the next instant or sorcery you cast this turn" do
    activate
    cast_bolt_at(p2)
    game.skip_choice!
    game.stack.resolve!

    expect(torque.counters.of_type(Magic::Counters.named("charge")).count).to eq(0)
    expect(p2.life).to eq(14)
  end

  it "lets the copy choose a new target" do
    victim = ResolvePermanent("Courser Of Kruphix", owner: p2)
    activate
    cast_bolt_at(p2)
    game.resolve_choice!
    game.resolve_choice!(target: victim)
    game.stack.resolve!

    expect(p2.life).to eq(17)
    expect(victim.damage).to eq(3)
  end

  it "copies only the next spell" do
    activate
    cast_bolt_at(p2)
    game.skip_choice!
    game.stack.resolve!
    torque.untap!
    cast_bolt_at(p2)
    game.stack.resolve!

    expect(p2.life).to eq(11)
  end

  it "doesn't copy creature spells" do
    activate
    card = Card("Grizzly Bears", owner: p1)
    p1.hand.add(card)
    p1.add_mana(green: 2)
    p1.cast(card:) { _1.pay_mana(generic: { green: 1 }, green: 1) }
    game.settle!

    expect(game.choices).to be_empty
  end
end
