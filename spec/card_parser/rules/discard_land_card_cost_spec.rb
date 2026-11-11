# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "{2}{B/G}{B/G}{B/G}, {T}, Discard a land card: Create a 1/1 black and green Worm creature token for each land card in your graveyard." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Worm Keeper {1}{B}
      Creature — Elf Druid
      {2}{B/G}{B/G}{B/G}, {T}, Discard a land card: Create a 1/1 black and green Worm creature token for each land card in your graveyard.
      1/1
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:keeper) { ResolvePermanent("Parsed Worm Keeper", owner: p1) }
  let(:worms) { p1.creatures.select { _1.name == "Worm" } }

  def activate(discard)
    p1.add_mana(black: 5)
    p1.activate_ability(ability: keeper.activated_abilities.first) do |a|
      a.pay_mana(generic: { black: 2 }, black: 3)
      a.pay_discard(discard)
    end
    game.stack.resolve!
  end

  it "discards a land card and makes a Worm for each land card in the graveyard, counting the discarded one" do
    p1.graveyard.add(Card("Forest", owner: p1))
    swamp = Card("Swamp", owner: p1)
    p1.hand.add(swamp)
    activate(swamp)

    expect(p1.graveyard.cards.map(&:name)).to include("Swamp")
    expect(worms.size).to eq(2)
  end

  it "cannot discard a card that is not a land card" do
    bears = Card("Grizzly Bears", owner: p1)
    p1.hand.add(bears)

    expect { activate(bears) }.to raise_error(/Invalid target chosen for discard/)
    expect(worms).to be_empty
  end
end
