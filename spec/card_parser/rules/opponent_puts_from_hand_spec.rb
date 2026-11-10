# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When you cast ~, if {C} wasn't spent to cast it, target opponent may put a creature card from their hand onto the battlefield." do
  include_context "two player game"

  let(:text) do
    "Parsed Gift Caster {1}{U}\nCreature — Eldrazi\nWhen you cast ~, if {C} wasn't spent to cast it, target opponent may put a creature card from their hand onto the battlefield.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedGiftCaster)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    p2.hand.add(Card("Grizzly Bears", owner: p2))
  end

  def cast_with(**mana)
    card = Card("Parsed Gift Caster", owner: p1)
    p1.hand.add(card)
    p1.add_mana(**mana)
    p1.cast(card: card) { |a| a.pay_mana(generic: { mana.keys.first => 1 }, blue: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets the opponent put a creature from their hand onto the battlefield" do
    cast_with(green: 1, blue: 1)
    bears = p2.hand.find { _1.name == "Grizzly Bears" }
    game.resolve_choice!(targets: bears)
    game.settle!

    expect(p2.creatures.map(&:name)).to eq(["Grizzly Bears"])
  end

  it "lets the opponent decline" do
    cast_with(green: 1, blue: 1)
    game.skip_choice!
    game.settle!

    expect(p2.creatures).to be_empty
  end

  it "does nothing when colorless mana was spent" do
    cast_with(colorless: 1, blue: 1)

    expect(game.choices).to be_empty
  end
end
