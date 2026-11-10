# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Exile the top two cards of your library. You may play them until the end of your next turn. / Create a Spellgorger Weird token." do
  include_context "two player game"

  let(:text) do
    "Parsed Maze {1}{R}\nEnchantment — Saga\n" \
      "I — Draw a card.\n" \
      "II — Exile the top two cards of your library. You may play them until the end of your next turn.\n" \
      "III — Create a Spellgorger Weird token.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedMaze)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  def weirds = game.battlefield.permanents.select { _1.name == "Spellgorger Weird" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles two cards, playable through the end of the next turn, then makes a Weird" do
    go_to_main_phase!
    ResolvePermanent("Parsed Maze", owner: p1)

    2.times { game.next_turn }
    # The draw step takes the top card first; the next two are the ones exiled.
    top_two = p1.library.cards[1, 2]
    go_to_main_phase!
    game.stack.resolve!
    game.settle!

    expect(game.exile.cards).to include(*top_two)
    expect(top_two.all? { game.play_permissions.permits?(_1, p1) }).to be(true)

    2.times { game.next_turn }
    go_to_main_phase!
    game.stack.resolve!
    game.settle!

    expect(weirds.size).to eq(1)
    expect(weirds.first.card.mana_value).to eq(3)
  end
end
