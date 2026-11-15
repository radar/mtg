# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

# Trigger rows added for "put a counter on each <group>" lines; any effect can follow them.
RSpec.describe "Triggers: scry or surveil, a <Type> dies, a nontoken creature an opponent controls dies, " \
               "a <qualified> creature you control enters, a token you control enters, a creature you control exploits" do
  include CardParserHelpers
  include_context "two player game"

  def plus(permanent) = permanent.counters.of_type(Magic::Counters::Plus1Plus1).count

  def supported!(text) = expect(Magic::CardParser::Coverage.check(text)).to(be_supported)

  context "with Denzilore Fatehold (whenever you scry or surveil)" do
    let(:text) do
      "Denzilore Fatehold {1}{W}{U}{U}\nLegendary Creature — Elder Sphinx\nFlash\nFlying\n" \
        "Whenever you scry or surveil, put a +1/+1 counter on each creature you control.\n3/4\n"
    end

    it "triggers on your scry and on your surveil, not an opponent's" do
      supported!(text)
      load_card(text)
      sphinx = ResolvePermanent("Denzilore Fatehold", owner: p1)

      p1.scry(amount: 1, top: [p1.library.first], bottom: [])
      game.settle!
      expect(plus(sphinx)).to eq(1)

      p1.surveil(amount: 1, graveyard: [], top: [p1.library.first])
      game.settle!
      expect(plus(sphinx)).to eq(2)

      p2.scry(amount: 1, top: [p2.library.first], bottom: [])
      game.settle!
      expect(plus(sphinx)).to eq(2)
    end
  end

  context "with Hungry Lynx (whenever a Rat dies)" do
    let(:text) { "Parsed Lynx {1}{G}\nCreature — Cat\nWhenever a Rat dies, put a +1/+1 counter on each Cat you control.\n2/2\n" }

    it "triggers on anyone's Rat only" do
      supported!(text)
      load_card(text)
      lynx = ResolvePermanent("Parsed Lynx", owner: p1)
      ResolvePermanent("Grizzly Bears", owner: p2).destroy!
      game.settle!
      expect(plus(lynx)).to eq(0)

      ResolvePermanent("Nightwhorl Hermit", owner: p2).destroy!
      game.settle!
      expect(plus(lynx)).to eq(1)
    end
  end

  context "with Fire Nation Sentinels (a nontoken creature an opponent controls dies)" do
    let(:text) do
      "Fire Nation Sentinels {3}{B}{B}\nCreature — Human Soldier\n" \
        "Whenever a nontoken creature an opponent controls dies, put a +1/+1 counter on each creature you control.\n4/4\n"
    end

    it "ignores your own creatures" do
      supported!(text)
      load_card(text)
      sentinels = ResolvePermanent("Fire Nation Sentinels", owner: p1)
      ResolvePermanent("Grizzly Bears", owner: p1).destroy!
      game.settle!
      expect(plus(sentinels)).to eq(0)

      ResolvePermanent("Grizzly Bears", owner: p2).destroy!
      game.settle!
      expect(plus(sentinels)).to eq(1)
    end
  end

  context "with Kellan Joins Up (a legendary creature you control enters)" do
    # The generator refuses legendary enchantments, so the test card is a plain one.
    let(:text) do
      "Parsed Kellan {G}{W}{U}\nEnchantment\n" \
        "Whenever a legendary creature you control enters, put a +1/+1 counter on each creature you control.\n"
    end

    it "triggers on legendary creatures only" do
      supported!(text)
      load_card(text)
      ResolvePermanent("Parsed Kellan", owner: p1)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      expect(plus(bears)).to eq(0)

      ResolvePermanent("Jazal Goldmane", owner: p1)
      expect(plus(bears)).to eq(1)
    end
  end

  context "with Wildwood Mentor (a token you control enters)" do
    let(:text) { "Wildwood Mentor {G}\nCreature — Human Warrior\nWhenever a token you control enters, put a +1/+1 counter on ~.\n1/1\n" }

    it "triggers on your tokens" do
      supported!(text)
      load_card(text)
      mentor = ResolvePermanent("Wildwood Mentor", owner: p1)
      ResolvePermanent("Grizzly Bears", owner: p1)
      expect(plus(mentor)).to eq(0)

      mentor.trigger_effect(:create_token, token_class: Magic::Tokens::Treasure)
      game.settle!
      expect(plus(mentor)).to eq(1)
    end
  end

  context "with Colonel Autumn (a creature you control exploits a creature)" do
    let(:text) do
      "Parsed Autumn {2}{R}{W}\nLegendary Creature — Human Soldier\n" \
        "Whenever a creature you control exploits a creature, put a +1/+1 counter on each creature you control.\n3/3\n"
    end

    it "triggers when your creature exploits" do
      supported!(text)
      load_card(text)
      autumn = ResolvePermanent("Parsed Autumn", owner: p1)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      theirs = ResolvePermanent("Grizzly Bears", owner: p2)

      game.notify!(Magic::Events::Exploited.new(permanent: theirs, exploited: theirs))
      game.settle!
      expect(plus(autumn)).to eq(0)

      game.notify!(Magic::Events::Exploited.new(permanent: bears, exploited: bears))
      game.settle!
      expect(plus(autumn)).to eq(1)
    end
  end
end
