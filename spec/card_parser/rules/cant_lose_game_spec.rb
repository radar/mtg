# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::CantLoseGame do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Eternal Herald {4}{W}{W}{W}\nCreature — Angel\nFlash\nFlying\n" \
      "You can't lose the game and your opponents can't win the game.\n6/6\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "keeps its controller in the game at 0 life, until it leaves" do
    herald = ResolvePermanent("Parsed Eternal Herald", owner: p1)
    p1.lose_life(20)
    game.settle!

    expect(p1.lost?).to be(false)

    herald.destroy!
    game.settle!

    expect(p1.lost?).to be(true)
  end

  it "stops a 'you lose the game' effect and an opponent's 'you win the game'" do
    herald = ResolvePermanent("Parsed Eternal Herald", owner: p1)
    herald.trigger_effect(:lose_game, player: p1)
    game.opponents(p2).each(&:lose!)

    expect(p1.lost?).to be(false)
  end

  it "doesn't protect the opponent" do
    ResolvePermanent("Parsed Eternal Herald", owner: p1)
    p2.lose_life(20)
    game.settle!

    expect(p2.lost?).to be(true)
  end

  it "doesn't stop its controller conceding" do
    ResolvePermanent("Parsed Eternal Herald", owner: p1)
    Magic::Actions::Concede.new(game:, player: p1).perform!

    expect(p1.lost?).to be(true)
  end
end
