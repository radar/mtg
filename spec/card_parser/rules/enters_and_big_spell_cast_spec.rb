# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'When ~ enters and whenever you cast a spell with mana value 4 or greater, ...'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Cinder {1}{R}\nCreature — Elemental\n" \
      "When ~ enters and whenever you cast a spell with mana value 4 or greater, you may discard a card. If you do, draw a card.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    load_card("Parsed Small {1}{R}\nCreature — Elemental\n1/1\n")
    load_card("Parsed Large {3}{R}\nCreature — Elemental\n4/4\n")
    go_to_main_phase!
  end

  it "offers the loot when it enters" do
    ResolvePermanent("Parsed Cinder", owner: p1)
    game.settle!

    expect(game.choices.any?).to be(true)
  end

  it "does not offer the loot on a mana value 2 spell" do
    ResolvePermanent("Parsed Cinder", owner: p1)
    game.settle!
    game.skip_choice!

    small = Card("Parsed Small", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(red: 2)
    p1.cast(card: small) { _1.pay_mana(generic: { red: 1 }, red: 1) }
    game.settle!

    expect(game.choices.any?).to be(false)
  end

  it "offers the loot on a mana value 4 spell" do
    ResolvePermanent("Parsed Cinder", owner: p1)
    game.settle!
    game.skip_choice!

    large = Card("Parsed Large", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(red: 4)
    p1.cast(card: large) { _1.pay_mana(generic: { red: 3 }, red: 1) }
    game.settle!

    expect(game.choices.any?).to be(true)
  end
end
