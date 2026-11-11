# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Return one or two target nonland permanents to their owners' hands. Then if you control a Merfolk, create a 1/1 white and blue Merfolk creature token for each permanent returned to its owner's hand this way." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Tidal Farewell {1}{U}
      Sorcery
      Return one or two target nonland permanents to their owners' hands. Then if you control a Merfolk, create a 1/1 white and blue Merfolk creature token for each permanent returned to its owner's hand this way.
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:theirs) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast(*targets)
    card = Card("Parsed Tidal Farewell", owner: p1)
    p1.hand.add(card)
    p1.add_mana(blue: 2)
    p1.cast(card:) { _1.pay_mana(generic: { blue: 1 }, blue: 1).targeting(*targets) }
    game.stack.resolve!
    game.settle!
  end

  def merfolk_tokens = p1.creatures.select { _1.name == "Merfolk" }

  it "returns each target to its owner's hand" do
    cast(mine, theirs)

    expect(p1.hand.cards.map(&:name)).to include("Grizzly Bears")
    expect(p2.hand.cards.map(&:name)).to include("Grizzly Bears")
    expect(p2.creatures).to be_empty
  end

  it "makes no tokens without a Merfolk" do
    cast(mine, theirs)

    expect(merfolk_tokens).to be_empty
  end

  context "when you control a Merfolk" do
    before { ResolvePermanent("Tributary Vaulter", owner: p1) }

    it "makes a token for each permanent returned" do
      cast(mine, theirs)

      expect(merfolk_tokens.size).to eq(2)
    end

    it "makes one token for a single permanent" do
      cast(theirs)

      expect(merfolk_tokens.size).to eq(1)
    end
  end
end
