# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::CastFromHandFree do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Omniscience {7}{U}{U}{U}\nEnchantment\nYou may cast spells from your hand without paying their mana costs.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  def bears_for(player) = Card("Grizzly Bears", owner: player).tap { player.hand.add(_1) }

  it "lets its controller cast spells from hand for nothing" do
    ResolvePermanent("Parsed Omniscience", owner: p1)
    p1.cast(card: bears_for(p1), pay_nothing: true)
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
  end

  it "still allows paying the mana cost normally" do
    ResolvePermanent("Parsed Omniscience", owner: p1)
    action = Magic::Actions::Cast.new(game:, player: p1, card: bears_for(p1))

    expect(action.mana_cost.cost).to eq({ generic: 1, green: 1 })
  end

  it "doesn't apply to the opponent or once it leaves the battlefield" do
    omniscience = ResolvePermanent("Parsed Omniscience", owner: p1)
    expect(Magic::Actions::Cast.new(game:, player: p2, card: bears_for(p2), pay_nothing: true).pays_nothing_instead?).to be(false)

    omniscience.destroy!
    game.settle!

    expect(Magic::Actions::Cast.new(game:, player: p1, card: bears_for(p1), pay_nothing: true).pays_nothing_instead?).to be(false)
  end

  it "doesn't apply to cards outside the hand" do
    ResolvePermanent("Parsed Omniscience", owner: p1)
    card = Card("Grizzly Bears", owner: p1).tap { p1.graveyard.add(_1) }

    expect(Magic::Actions::Cast.new(game:, player: p1, card:, pay_nothing: true).pays_nothing_instead?).to be(false)
  end
end
