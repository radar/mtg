# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{T}: Add {R}. When that mana is spent to cast a red instant or sorcery spell, copy that spell and you may choose new targets for the copy.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Pyro Goggles {5}\nLegendary Artifact\n{T}: Add {R}. When that mana is spent to cast a red instant or sorcery spell, copy that spell and you may choose new targets for the copy.\n"
  end
  let(:blue_text) { "Parsed Blue Insight {1}{U}\nInstant\nDraw a card.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedPyroGoggles)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    unless Magic::Cards.const_defined?(:ParsedBlueInsight)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(blue_text)))
    end
    go_to_main_phase!
  end

  let!(:goggles) { ResolvePermanent("Parsed Pyro Goggles", owner: p1) }

  def tap_goggles = p1.activate_ability(ability: goggles.activated_abilities.first)

  def cast_bolt_at(target)
    bolt = Card("Lightning Bolt", owner: p1)
    p1.hand.add(bolt)
    p1.cast(card: bolt) { _1.pay_mana(red: 1).targeting(target) }
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "copies a red instant cast with its mana" do
    tap_goggles
    cast_bolt_at(p2)
    game.skip_choice! # keep the copy's target
    game.stack.resolve!

    expect(goggles).to be_tapped
    expect(p2.life).to eq(14)
  end

  it "lets the copy choose a new target" do
    victim = ResolvePermanent("Courser Of Kruphix", owner: p2)
    tap_goggles
    cast_bolt_at(p2)
    game.resolve_choice!
    game.resolve_choice!(target: victim)
    game.stack.resolve!

    expect(p2.life).to eq(17)
    expect(victim.damage).to eq(3)
  end

  it "doesn't copy a red spell paid for with other mana" do
    p1.add_mana(red: 1)
    cast_bolt_at(p2)
    game.stack.resolve!

    expect(game.choices).to be_empty
    expect(p2.life).to eq(17)
  end

  it "doesn't copy a non-red instant cast with its mana" do
    tap_goggles
    p1.add_mana(blue: 1)
    card = Card("Parsed Blue Insight", owner: p1)
    p1.hand.add(card)
    library = p1.library.count
    p1.cast(card:) { _1.pay_mana(generic: { red: 1 }, blue: 1) }
    game.settle!

    expect(game.choices).to be_empty
    game.stack.resolve!
    expect(p1.graveyard.cards).to include(card)
    expect(p1.library.count).to eq(library - 1) # one draw, no copy
  end

  it "copies only the spell its mana paid for" do
    tap_goggles
    cast_bolt_at(p2)
    game.skip_choice!
    game.stack.resolve!
    p1.add_mana(red: 1)
    cast_bolt_at(p2)
    game.stack.resolve!

    expect(p2.life).to eq(11)
  end
end
