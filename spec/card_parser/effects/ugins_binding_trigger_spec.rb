# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever you cast a colorless spell with mana value 7 or greater, you may exile ~ from your graveyard. When you do, return each nonland permanent you don't control to its owner's hand." do
  include_context "two player game"

  let(:text) do
    "Parsed Unbinding {2}{U}\nInstant\nDevoid\n" \
      "Return target nonland permanent you don't control to its owner's hand.\n" \
      "Whenever you cast a colorless spell with mana value 7 or greater, you may exile this card from your graveyard. " \
      "When you do, return each nonland permanent you don't control to its owner's hand.\n"
  end
  let(:titan_text) { "Parsed Titan {7}\nArtifact Creature — Construct\n8/8\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedUnbinding)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    unless Magic::Cards.const_defined?(:ParsedTitan)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(titan_text)))
    end
    unless Magic::Cards.const_defined?(:ParsedBindingGiant)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse("Parsed Binding Giant {5}{G}{G}\nCreature — Giant\n8/8\n")))
    end
    go_to_main_phase!
  end

  let!(:unbinding) { Card("Parsed Unbinding", owner: p1) }
  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:forest) { ResolvePermanent("Forest", owner: p2) }

  before { p1.graveyard.add(unbinding) }

  def cast_titan
    titan = Card("Parsed Titan", owner: p1)
    p1.hand.add(titan)
    p1.add_mana(colorless: 7)
    p1.cast(card: titan) { |a| a.pay_mana(generic: { colorless: 7 }) }
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles itself, then returns each of the opponent's nonland permanents" do
    cast_titan
    game.resolve_choice!
    game.settle!

    expect(game.exile.cards).to include(unbinding)
    expect(p2.hand.cards.map(&:name)).to include("Grizzly Bears")
    expect(game.battlefield.permanents).to include(forest, mine)
    expect(game.battlefield.permanents).not_to include(bear)
  end

  it "does nothing when declined" do
    cast_titan
    game.skip_choice!
    game.settle!

    expect(p1.graveyard.cards).to include(unbinding)
    expect(game.battlefield.permanents).to include(bear)
  end

  it "ignores a coloured spell with mana value 7" do
    giant = Card("Parsed Binding Giant", owner: p1)
    p1.hand.add(giant)
    p1.add_mana(green: 7)
    p1.cast(card: giant) { |a| a.pay_mana(generic: { green: 5 }, green: 2) }
    game.settle!

    expect(game.choices).to be_empty
    expect(p1.graveyard.cards).to include(unbinding)
  end
end
