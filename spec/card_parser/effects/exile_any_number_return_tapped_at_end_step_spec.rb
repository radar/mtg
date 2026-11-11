# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Exile any number of target creatures. At the beginning of the next end step, return those cards to the battlefield tapped under their owners' control." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Gentle Light {2}{W}
      Instant
      Exile any number of target creatures. At the beginning of the next end step, return those cards to the battlefield tapped under their owners' control.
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
    card = Card("Parsed Gentle Light", owner: p1)
    p1.hand.add(card)
    p1.add_mana(white: 3)
    p1.cast(card:) { _1.pay_mana(generic: { white: 2 }, white: 1).targeting(*targets) }
    game.stack.resolve!
    game.settle!
  end

  def end_step!
    game.notify!(Magic::Events::BeginningOfEndStep.new(active_player: p1))
    game.settle!
  end

  it "exiles every chosen creature, and no others" do
    cast(mine)

    expect(mine.card.zone).to be_exile
    expect(theirs.zone).to be_battlefield
  end

  it "returns them tapped under their owners' control at the next end step" do
    cast(mine, theirs)
    end_step!

    expect(p1.creatures.map(&:name)).to eq(["Grizzly Bears"])
    expect(p2.creatures.map(&:name)).to eq(["Grizzly Bears"])
    expect(p1.creatures + p2.creatures).to all(be_tapped)
  end

  it "returns them only once" do
    cast(mine)
    end_step!
    end_step!

    expect(p1.creatures.count).to eq(1)
  end
end
