# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed '{W}, {T}: Remove any number of counters from target creature you control. Activate only as a sorcery.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Evermore {1}{W}\nCreature — Elf\n{W}, {T}: Remove any number of counters from target creature you control. Activate only as a sorcery.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:evermore) { ResolvePermanent("Parsed Evermore", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def counters_on(permanent, type) = permanent.counters.of_type(type).count

  def activate!
    p1.add_mana(white: 1)
    p1.activate_ability(ability: evermore.activated_abilities.first) { _1.pay_mana(white: 1).targeting(bears) }
    game.stack.resolve!
  end

  context "when the creature has counters" do
    before do
      bears.add_counter(Magic::Counters::Plus1Plus1, amount: 3)
      bears.add_counter(Magic::Counters::Stun, amount: 1)
      game.settle!
    end

    it "removes the chosen number of each counter type" do
      activate!
      game.resolve_choice!(counters: { Magic::Counters::Plus1Plus1 => 2, Magic::Counters::Stun => 1 })

      expect(counters_on(bears, Magic::Counters::Plus1Plus1)).to eq(1)
      expect(counters_on(bears, Magic::Counters::Stun)).to eq(0)
    end

    it "removes none when the player skips" do
      activate!
      game.skip_choice!

      expect(counters_on(bears, Magic::Counters::Plus1Plus1)).to eq(3)
      expect(counters_on(bears, Magic::Counters::Stun)).to eq(1)
    end

    it "rejects removing more counters than there are" do
      activate!

      expect { game.resolve_choice!(counters: { Magic::Counters::Stun => 2 }) }.to raise_error(ArgumentError)
    end
  end

  it "asks nothing when the creature has no counters" do
    activate!

    expect(game.choices).to be_empty
  end

  it "can only be activated as a sorcery" do
    current_turn.end!
    p1.add_mana(white: 1)

    expect { p1.activate_ability(ability: evermore.activated_abilities.first) { _1.pay_mana(white: 1).targeting(bears) } }
      .to raise_error(Magic::IllegalAction)
  end
end
