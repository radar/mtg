# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ dies, if it had a revival counter on it, return it to the battlefield with one fewer revival counter on it at the beginning of the next end step." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Nine-Lives Familiar {1}{B}{B}\nCreature — Cat\n" \
      "This creature enters with eight revival counters on it if you cast it.\n" \
      "When this creature dies, if it had a revival counter on it, return it to the battlefield with one fewer revival counter on it " \
      "at the beginning of the next end step.\n1/1\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  def familiar = p1.creatures.find { _1.name == "Parsed Nine-Lives Familiar" }
  def revival = familiar.counters.of_type(Magic::Counters::Revival).count

  def end_step!
    game.notify!(Magic::Events::BeginningOfEndStep.new(active_player: p1))
    game.settle!
  end

  def die!
    familiar.destroy!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "enters with eight revival counters when cast, and comes back at the next end step with one fewer" do
    p1.add_mana(black: 3)
    p1.cast(card: Card("Parsed Nine-Lives Familiar", owner: p1)) { _1.pay_mana(generic: { black: 1 }, black: 2) }
    game.stack.resolve!
    expect(revival).to eq(8)

    die!
    expect(familiar).to be_nil
    end_step!
    expect(revival).to eq(7)
  end

  it "comes back with no counters from its last one, and then stays dead" do
    # ResolvePermanent resolves it as a cast spell: eight counters. Leave one.
    permanent = ResolvePermanent("Parsed Nine-Lives Familiar", owner: p1)
    permanent.remove_counter(counter_type: Magic::Counters::Revival, amount: 7)
    game.settle!
    expect(revival).to eq(1)

    die!
    end_step!
    expect(familiar).not_to be_nil
    expect(revival).to eq(0)

    die!
    end_step!
    expect(familiar).to be_nil
    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Nine-Lives Familiar")
  end

  it "doesn't come back if the card left the graveyard" do
    ResolvePermanent("Parsed Nine-Lives Familiar", owner: p1)
    die!
    card = p1.graveyard.cards.find { _1.name == "Parsed Nine-Lives Familiar" }
    card.move_to_hand!
    end_step!
    expect(familiar).to be_nil
  end
end
